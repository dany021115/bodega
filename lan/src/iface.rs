//! The room's network interface: frames to and from this computer.

use std::{future::Future, io};

#[cfg(test)]
use tokio::sync::{Mutex, mpsc};

/// Ethernet frames between the room and this computer.
pub trait Iface: Send + Sync + 'static {
    /// The next frame this computer sends into the room.
    fn recv(&self, buf: &mut [u8]) -> impl Future<Output = io::Result<usize>> + Send;
    /// Delivers a frame from the room to this computer.
    fn send(&self, frame: &[u8]) -> impl Future<Output = io::Result<()>> + Send;
}

/// The real interface: a `feth` pair on the Mac, a TAP device on Linux (LN3).
impl Iface for tun_rs::AsyncDevice {
    async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
        tun_rs::AsyncDevice::recv(self, buf).await
    }

    async fn send(&self, frame: &[u8]) -> io::Result<()> {
        tun_rs::AsyncDevice::send(self, frame).await.map(|_| ())
    }
}

/// An interface in memory, for tests: [MemHost] plays this computer.
#[cfg(test)]
pub struct MemIface {
    from_host: Mutex<mpsc::UnboundedReceiver<Vec<u8>>>,
    to_host: mpsc::UnboundedSender<Vec<u8>>,
}

#[cfg(test)]
pub struct MemHost {
    pub send: mpsc::UnboundedSender<Vec<u8>>,
    pub recv: mpsc::UnboundedReceiver<Vec<u8>>,
}

#[cfg(test)]
pub fn mem() -> (MemIface, MemHost) {
    let (send, from_host) = mpsc::unbounded_channel();
    let (to_host, recv) = mpsc::unbounded_channel();
    (
        MemIface {
            from_host: Mutex::new(from_host),
            to_host,
        },
        MemHost { send, recv },
    )
}

#[cfg(test)]
impl Iface for MemIface {
    async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
        let frame = self
            .from_host
            .lock()
            .await
            .recv()
            .await
            .ok_or(io::ErrorKind::BrokenPipe)?;
        let n = frame.len().min(buf.len());
        buf[..n].copy_from_slice(&frame[..n]);
        Ok(n)
    }

    async fn send(&self, frame: &[u8]) -> io::Result<()> {
        self.to_host
            .send(frame.to_vec())
            .map_err(|_| io::ErrorKind::BrokenPipe.into())
    }
}
