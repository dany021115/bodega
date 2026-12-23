//! The pipe between the room process and the Windows service (windows-rooms
//! WR3). Each message is a kind, a 2-byte big-endian length, and that many
//! bytes: an Ethernet frame, or one JSON object of control.

use std::{io, sync::Arc};

use tokio::{
    io::{AsyncRead, AsyncReadExt, AsyncWrite, AsyncWriteExt},
    sync::Mutex,
};

use crate::iface::Iface;

pub const FRAME: u8 = 0;
pub const CONTROL: u8 = 1;
/// Longer than any frame (MTU 1100 + 14) or control line.
pub const MAX: usize = 1600;

/// [bytes] as one message of [kind].
pub fn encode(kind: u8, bytes: &[u8]) -> Vec<u8> {
    debug_assert!(bytes.len() <= MAX);
    let mut out = Vec::with_capacity(3 + bytes.len());
    out.push(kind);
    out.extend_from_slice(&(bytes.len() as u16).to_be_bytes());
    out.extend_from_slice(bytes);
    out
}

/// The next message. An unknown kind or a message over [MAX] is an error,
/// which ends the connection.
pub async fn read(reader: &mut (impl AsyncRead + Unpin)) -> io::Result<(u8, Vec<u8>)> {
    let mut head = [0; 3];
    reader.read_exact(&mut head).await?;
    let len = usize::from(u16::from_be_bytes([head[1], head[2]]));
    if head[0] > CONTROL || len > MAX {
        return Err(io::Error::new(io::ErrorKind::InvalidData, "bad message"));
    }
    let mut bytes = vec![0; len];
    reader.read_exact(&mut bytes).await?;
    Ok((head[0], bytes))
}

/// Writes one message of [kind].
pub async fn write<W: AsyncWrite + Unpin>(
    writer: &Mutex<W>,
    kind: u8,
    bytes: &[u8],
) -> io::Result<()> {
    let mut writer = writer.lock().await;
    writer.write_all(&encode(kind, bytes)).await?;
    writer.flush().await
}

/// The room's interface on Windows: frames through the service's pipe. A
/// control message from the service, or a broken pipe, means the adapter is
/// gone, and [lost] gets why.
#[cfg_attr(not(windows), allow(dead_code))]
pub struct PipeIface<R, W> {
    pub reader: Mutex<R>,
    pub writer: Arc<Mutex<W>>,
    pub lost: Box<dyn Fn(String) + Send + Sync>,
}

impl<R, W> Iface for PipeIface<R, W>
where
    R: AsyncRead + Unpin + Send + 'static,
    W: AsyncWrite + Unpin + Send + 'static,
{
    async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
        let message = read(&mut *self.reader.lock().await).await;
        match message {
            Ok((FRAME, frame)) if frame.len() <= buf.len() => {
                buf[..frame.len()].copy_from_slice(&frame);
                Ok(frame.len())
            }
            other => {
                let why = match other {
                    Ok((CONTROL, line)) => serde_json::from_slice::<serde_json::Value>(&line)
                        .ok()
                        .and_then(|v| v["error"].as_str().map(str::to_string))
                        .unwrap_or_else(|| "iface: the rooms' service stopped".into()),
                    _ => "iface: the rooms' service stopped".into(),
                };
                (self.lost)(why.clone());
                Err(io::Error::other(why))
            }
        }
    }

    async fn send(&self, frame: &[u8]) -> io::Result<()> {
        write(&self.writer, FRAME, frame).await
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio::io::{AsyncWriteExt, duplex};

    #[tokio::test]
    async fn messages_go_through_whole() {
        let (mut a, mut b) = duplex(4096);
        a.write_all(&encode(FRAME, &[1, 2, 3])).await.unwrap();
        a.write_all(&encode(CONTROL, br#"{"x":1}"#)).await.unwrap();
        a.write_all(&encode(FRAME, &[])).await.unwrap();
        assert_eq!(read(&mut b).await.unwrap(), (FRAME, vec![1, 2, 3]));
        assert_eq!(
            read(&mut b).await.unwrap(),
            (CONTROL, br#"{"x":1}"#.to_vec())
        );
        assert_eq!(read(&mut b).await.unwrap(), (FRAME, vec![]));
    }

    #[tokio::test]
    async fn an_unknown_kind_or_a_long_message_ends_it() {
        let (mut a, mut b) = duplex(4096);
        a.write_all(&[2, 0, 1, 9]).await.unwrap();
        assert!(read(&mut b).await.is_err());
        let (mut a, mut b) = duplex(4096);
        a.write_all(&[FRAME, 0x06, 0x41]).await.unwrap(); // 1601
        assert!(read(&mut b).await.is_err());
        let (a, mut b) = duplex(4096);
        drop(a);
        assert!(read(&mut b).await.is_err());
    }

    #[tokio::test]
    async fn the_pipe_iface_carries_frames_and_reports_the_end() {
        let (room, service) = duplex(4096);
        let (r, w) = tokio::io::split(room);
        let (mut sr, sw) = tokio::io::split(service);
        let lost = Arc::new(std::sync::Mutex::new(None));
        let l = lost.clone();
        let iface = PipeIface {
            reader: Mutex::new(r),
            writer: Arc::new(Mutex::new(w)),
            lost: Box::new(move |why| *l.lock().unwrap() = Some(why)),
        };
        iface.send(&[7; 60]).await.unwrap();
        assert_eq!(read(&mut sr).await.unwrap(), (FRAME, vec![7; 60]));
        let sw = Mutex::new(sw);
        write(&sw, FRAME, &[9; 42]).await.unwrap();
        let mut buf = [0; 1514];
        assert_eq!(iface.recv(&mut buf).await.unwrap(), 42);
        write(&sw, CONTROL, br#"{"error":"config: bad"}"#)
            .await
            .unwrap();
        assert!(iface.recv(&mut buf).await.is_err());
        assert_eq!(lost.lock().unwrap().as_deref(), Some("config: bad"));
    }
}
