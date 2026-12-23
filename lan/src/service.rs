//! The rooms' service on Windows (windows-rooms WR3): LN2's parent. It holds
//! the room's adapter, passes its frames to the room process through a pipe,
//! applies the room's address and the alias routes after the parent's checks,
//! and removes the adapter when the room process goes.
//!
//! [handle] is the whole connection, over any [Adapter] and any stream, so
//! it is tested on every system; the service and the pipe are Windows'.
#![cfg_attr(not(windows), allow(dead_code))]

use std::{collections::HashSet, io, net::Ipv4Addr, sync::Arc};

use tokio::{
    io::{AsyncRead, AsyncWrite},
    sync::{Mutex, watch},
};

use crate::{
    iface::Iface,
    parent::{self, Config, Routes},
    pipe::{self, CONTROL, FRAME},
};

/// The room's adapter as the service uses it.
pub trait Adapter: Iface + Routes {
    /// Sets the room's address and MTU.
    fn configure(&self, config: &Config) -> io::Result<()>;
    /// The lowest metric, so limited broadcasts go out of it (WR4, WR5).
    fn set_metric(&self) -> io::Result<()>;
    /// The Private network category (WR4).
    fn set_private(&self);
}

/// One room: the adapter named [name] for the room process at the other end
/// of [conn], until it goes or [stop] turns true. The adapter goes with it.
pub async fn handle<A, S>(adapter: A, name: &str, conn: S, mut stop: watch::Receiver<bool>)
where
    A: Adapter,
    S: AsyncRead + AsyncWrite + Send + 'static,
{
    let (mut reader, writer) = tokio::io::split(conn);
    let writer = Arc::new(Mutex::new(writer));
    let hello = serde_json::json!({ "iface": name }).to_string();
    if pipe::write(&writer, CONTROL, hello.as_bytes())
        .await
        .is_err()
    {
        return;
    }
    let adapter = Arc::new(adapter);
    let (a, w) = (adapter.clone(), writer.clone());
    let out = tokio::spawn(async move {
        let mut buf = vec![0; 2048];
        while let Ok(n) = a.recv(&mut buf).await {
            if n <= pipe::MAX && pipe::write(&w, FRAME, &buf[..n]).await.is_err() {
                break;
            }
        }
    });
    let (mut configured, mut room, mut routed) = (false, None, HashSet::new());
    loop {
        let message = tokio::select! {
            message = pipe::read(&mut reader) => message,
            _ = stop.wait_for(|stop| *stop) => break,
        };
        match message {
            Ok((FRAME, frame)) => {
                let _ = adapter.send(&frame).await;
            }
            Ok((_, line)) => {
                let line = String::from_utf8_lossy(&line);
                if configured {
                    if let Some(own) = room {
                        parent::apply_route(&line, own, &mut routed, &*adapter);
                    }
                    continue;
                }
                configured = true;
                match configure(&*adapter, &line) {
                    Ok(own) => room = Some(own),
                    Err(error) => {
                        let error = serde_json::json!({ "error": error }).to_string();
                        let _ = pipe::write(&writer, CONTROL, error.as_bytes()).await;
                        break;
                    }
                }
            }
            Err(_) => break,
        }
    }
    out.abort();
    let _ = out.await;
    // The last reference: dropping it removes the adapter, and its routes.
    drop(adapter);
}

/// The room's address and MTU from its one config line, then the metric and
/// the category; the address, if all went well.
fn configure(adapter: &impl Adapter, line: &str) -> Result<Ipv4Addr, String> {
    let config = parent::parse_config(line)?;
    adapter
        .configure(&config)
        .map_err(|e| format!("config: {e}"))?;
    adapter.set_metric().map_err(|e| format!("config: {e}"))?;
    adapter.set_private();
    Ok(config.address)
}

#[cfg(windows)]
pub use windows::{connect, run};

#[cfg(windows)]
mod windows {
    use std::{
        ffi::{OsString, c_void},
        io,
        net::Ipv4Addr,
        process::ExitCode,
        sync::{
            Arc,
            atomic::{AtomicBool, Ordering},
        },
        time::Duration,
    };

    use tokio::{
        io::{ReadHalf, WriteHalf},
        net::windows::named_pipe::{
            ClientOptions, NamedPipeClient, NamedPipeServer, ServerOptions,
        },
        sync::{Mutex, watch},
        task::JoinSet,
    };
    use tun_rs::{AsyncDevice, SyncDevice};
    use windows_service::{
        define_windows_service,
        service::{
            ServiceControl, ServiceControlAccept, ServiceExitCode, ServiceState, ServiceStatus,
            ServiceType,
        },
        service_control_handler::{self, ServiceControlHandlerResult},
        service_dispatcher,
    };
    use windows_sys::Win32::{
        Foundation::{ERROR_PIPE_BUSY, LocalFree},
        Security::{
            Authorization::{
                ConvertStringSecurityDescriptorToSecurityDescriptorW, SDDL_REVISION_1,
            },
            SECURITY_ATTRIBUTES,
        },
    };

    use super::{Adapter, handle};
    use crate::{
        iface::Iface,
        parent::{Config, Routes},
        pipe::{self, CONTROL},
        platform,
    };

    const SERVICE: &str = "BodegaLan";
    const PIPE: &str = r"\\.\pipe\bodega-lan";
    /// Only this computer's interactive users, SYSTEM and administrators.
    const SDDL: &str = "D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GRGW;;;IU)";

    define_windows_service!(ffi_main, service_main);

    /// `bodega-lan.exe --service`, as Windows' service manager starts it.
    pub fn run() -> ExitCode {
        match service_dispatcher::start(SERVICE, ffi_main) {
            Ok(()) => ExitCode::SUCCESS,
            Err(_) => ExitCode::FAILURE,
        }
    }

    fn service_main(_: Vec<OsString>) {
        let (stop, stopped) = watch::channel(false);
        let handler = move |event| match event {
            ServiceControl::Stop | ServiceControl::Shutdown => {
                let _ = stop.send(true);
                ServiceControlHandlerResult::NoError
            }
            ServiceControl::Interrogate => ServiceControlHandlerResult::NoError,
            _ => ServiceControlHandlerResult::NotImplemented,
        };
        let Ok(status) = service_control_handler::register(SERVICE, handler) else {
            return;
        };
        let report = |state, accepted| {
            let _ = status.set_service_status(ServiceStatus {
                service_type: ServiceType::OWN_PROCESS,
                current_state: state,
                controls_accepted: accepted,
                exit_code: ServiceExitCode::Win32(0),
                checkpoint: 0,
                wait_hint: Duration::from_secs(5),
                process_id: None,
            });
        };
        report(
            ServiceState::Running,
            ServiceControlAccept::STOP | ServiceControlAccept::SHUTDOWN,
        );
        if let Ok(runtime) = tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .build()
        {
            runtime.block_on(serve_pipe(stopped));
        }
        report(ServiceState::Stopped, ServiceControlAccept::empty());
    }

    /// Serves the pipe: one room at a time, `busy` to anyone else, until
    /// [stop]. Then waits for the room to remove its adapter.
    async fn serve_pipe(stop: watch::Receiver<bool>) {
        let busy = Arc::new(AtomicBool::new(false));
        let mut rooms = JoinSet::new();
        let mut first = true;
        loop {
            if *stop.borrow() {
                break;
            }
            let server = match server(first) {
                Ok(server) => server,
                Err(_) => {
                    tokio::time::sleep(Duration::from_secs(1)).await;
                    continue;
                }
            };
            first = false;
            let mut s = stop.clone();
            tokio::select! {
                connected = server.connect() => if connected.is_err() { continue },
                _ = s.wait_for(|stop| *stop) => break,
            }
            if busy.swap(true, Ordering::SeqCst) {
                tokio::spawn(refuse(server, "busy".into()));
                continue;
            }
            let (busy, stop) = (busy.clone(), stop.clone());
            rooms.spawn(async move {
                room(server, stop).await;
                busy.store(false, Ordering::SeqCst);
            });
        }
        while rooms.join_next().await.is_some() {}
    }

    /// A pipe instance only local clients reach, with [SDDL]. The first one
    /// must be the first of its name, so no one else holds the name.
    fn server(first: bool) -> io::Result<NamedPipeServer> {
        let sddl: Vec<u16> = SDDL.encode_utf16().chain([0]).collect();
        let mut descriptor = std::ptr::null_mut();
        // SAFETY: a NUL-terminated string; the descriptor is freed below.
        let made = unsafe {
            ConvertStringSecurityDescriptorToSecurityDescriptorW(
                sddl.as_ptr(),
                SDDL_REVISION_1,
                &mut descriptor,
                std::ptr::null_mut(),
            )
        };
        if made == 0 {
            return Err(io::Error::last_os_error());
        }
        let mut attributes = SECURITY_ATTRIBUTES {
            nLength: size_of::<SECURITY_ATTRIBUTES>() as u32,
            lpSecurityDescriptor: descriptor,
            bInheritHandle: 0,
        };
        // SAFETY: [attributes] and its descriptor outlive the call.
        let server = unsafe {
            ServerOptions::new()
                .first_pipe_instance(first)
                .reject_remote_clients(true)
                .create_with_security_attributes_raw(
                    PIPE,
                    (&mut attributes as *mut SECURITY_ATTRIBUTES).cast::<c_void>(),
                )
        };
        // SAFETY: allocated by the conversion above, used no more.
        unsafe { LocalFree(descriptor) };
        server
    }

    async fn refuse(server: NamedPipeServer, error: String) {
        let writer = Mutex::new(server);
        let error = serde_json::json!({ "error": error }).to_string();
        let _ = pipe::write(&writer, CONTROL, error.as_bytes()).await;
    }

    async fn room(server: NamedPipeServer, stop: watch::Receiver<bool>) {
        let made = platform::create().and_then(|(device, name)| Ok((Win::new(device)?, name)));
        match made {
            Ok((adapter, name)) => handle(adapter, &name, server, stop).await,
            Err(e) => refuse(server, format!("iface: {e}")).await,
        }
    }

    /// The TAP adapter (WR4).
    struct Win {
        device: AsyncDevice,
        index: u32,
    }

    impl Win {
        fn new(device: SyncDevice) -> io::Result<Self> {
            let index = device.if_index()?;
            Ok(Self {
                device: AsyncDevice::new(device)?,
                index,
            })
        }
    }

    impl Iface for Win {
        async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
            self.device.recv(buf).await
        }

        async fn send(&self, frame: &[u8]) -> io::Result<()> {
            self.device.send(frame).await.map(|_| ())
        }
    }

    impl Routes for Win {
        fn route_alias(&self, alias: Ipv4Addr, via: Ipv4Addr, again: bool) {
            platform::route_alias(alias, via, self.index, again);
        }
        fn unroute_alias(&self, alias: Ipv4Addr) {
            platform::unroute_alias(alias, self.index);
        }
        fn routed_by_default(&self, alias: Ipv4Addr) -> bool {
            platform::routed_by_default(alias)
        }
    }

    impl Adapter for Win {
        fn configure(&self, config: &Config) -> io::Result<()> {
            self.device
                .set_network_address(config.address, config.prefix, None)?;
            self.device.set_mtu(config.mtu)
        }

        fn set_metric(&self) -> io::Result<()> {
            self.device.set_metric(1)
        }

        fn set_private(&self) {
            platform::set_private(self.index);
        }
    }

    /// The room process's side: connects to the service and reads its
    /// answer, the adapter's name or an error (`not-installed` with no
    /// service, `busy` with another room open).
    pub async fn connect() -> Result<
        (
            String,
            ReadHalf<NamedPipeClient>,
            WriteHalf<NamedPipeClient>,
        ),
        String,
    > {
        let mut tries = 0;
        let client = loop {
            match ClientOptions::new().open(PIPE) {
                Ok(client) => break client,
                // Between two instances of the pipe.
                Err(e) if e.raw_os_error() == Some(ERROR_PIPE_BUSY as i32) && tries < 20 => {
                    tries += 1;
                    tokio::time::sleep(Duration::from_millis(100)).await;
                }
                Err(e) if e.kind() == io::ErrorKind::NotFound => {
                    return Err("not-installed".into());
                }
                Err(e) => return Err(format!("iface: {e}")),
            }
        };
        let (mut reader, writer) = tokio::io::split(client);
        let (kind, hello) = pipe::read(&mut reader)
            .await
            .map_err(|e| format!("iface: {e}"))?;
        let hello: serde_json::Value =
            serde_json::from_slice(&hello).map_err(|_| "iface: hello".to_string())?;
        if let Some(error) = hello["error"].as_str() {
            return Err(error.into());
        }
        match (kind, hello["iface"].as_str()) {
            (CONTROL, Some(name)) => Ok((name.into(), reader, writer)),
            _ => Err("iface: hello".into()),
        }
    }
}

#[cfg(test)]
mod tests {
    use std::sync::{
        Mutex as StdMutex,
        atomic::{AtomicBool, Ordering},
    };

    use tokio::{
        io::duplex,
        sync::mpsc::{UnboundedReceiver, UnboundedSender, unbounded_channel},
    };

    use super::*;

    /// An adapter in memory that records what is done to it.
    struct Fake {
        log: Arc<StdMutex<Vec<String>>>,
        /// Frames this computer sends into the room.
        sent: Mutex<UnboundedReceiver<Vec<u8>>>,
        /// Frames the room delivers to this computer.
        delivered: UnboundedSender<Vec<u8>>,
        dropped: Arc<AtomicBool>,
    }

    struct Computer {
        log: Arc<StdMutex<Vec<String>>>,
        send: UnboundedSender<Vec<u8>>,
        delivered: UnboundedReceiver<Vec<u8>>,
        dropped: Arc<AtomicBool>,
    }

    fn fake() -> (Fake, Computer) {
        let (send, sent) = unbounded_channel();
        let (deliver, delivered) = unbounded_channel();
        let (log, dropped) = (Arc::default(), Arc::new(AtomicBool::new(false)));
        let fake = Fake {
            log: Arc::clone(&log),
            sent: Mutex::new(sent),
            delivered: deliver,
            dropped: Arc::clone(&dropped),
        };
        let computer = Computer {
            log,
            send,
            delivered,
            dropped,
        };
        (fake, computer)
    }

    impl Drop for Fake {
        fn drop(&mut self) {
            self.dropped.store(true, Ordering::SeqCst);
        }
    }

    impl Fake {
        fn note(&self, line: String) {
            self.log.lock().unwrap().push(line);
        }
    }

    impl Iface for Fake {
        async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
            let frame = self.sent.lock().await.recv().await;
            let frame = frame.ok_or_else(|| io::Error::other("gone"))?;
            buf[..frame.len()].copy_from_slice(&frame);
            Ok(frame.len())
        }

        async fn send(&self, frame: &[u8]) -> io::Result<()> {
            let _ = self.delivered.send(frame.to_vec());
            Ok(())
        }
    }

    impl Routes for Fake {
        fn route_alias(&self, alias: Ipv4Addr, via: Ipv4Addr, _again: bool) {
            self.note(format!("route {alias} via {via}"));
        }
        fn unroute_alias(&self, alias: Ipv4Addr) {
            self.note(format!("unroute {alias}"));
        }
        fn routed_by_default(&self, _alias: Ipv4Addr) -> bool {
            true
        }
        fn is_local(&self, _alias: Ipv4Addr) -> bool {
            false
        }
    }

    impl Adapter for Fake {
        fn configure(&self, config: &Config) -> io::Result<()> {
            let line = format!("{}/{} mtu {}", config.address, config.prefix, config.mtu);
            self.note(line);
            Ok(())
        }
        fn set_metric(&self) -> io::Result<()> {
            self.note("metric 1".into());
            Ok(())
        }
        fn set_private(&self) {
            self.note("private".into());
        }
    }

    type Room = (
        tokio::io::ReadHalf<tokio::io::DuplexStream>,
        Mutex<tokio::io::WriteHalf<tokio::io::DuplexStream>>,
    );

    /// A room process connected to [handle] over [adapter]; past the hello.
    async fn connect(adapter: Fake) -> (Room, watch::Sender<bool>, tokio::task::JoinHandle<()>) {
        let (room, service) = duplex(16 * 1024);
        let (stop, stopped) = watch::channel(false);
        let task = tokio::spawn(handle(adapter, "Bodega room", service, stopped));
        let (mut r, w) = tokio::io::split(room);
        let hello = pipe::read(&mut r).await.unwrap();
        assert_eq!(hello, (CONTROL, br#"{"iface":"Bodega room"}"#.to_vec()));
        ((r, Mutex::new(w)), stop, task)
    }

    const CONFIG: &[u8] = br#"{"address":"10.78.42.3","prefix":24,"mtu":1100}"#;

    #[tokio::test]
    async fn frames_pass_both_ways_and_the_adapter_goes_with_the_room() {
        let (fake, mut computer) = fake();
        let ((mut r, w), _stop, task) = connect(fake).await;
        computer.send.send(vec![1; 60]).unwrap();
        assert_eq!(pipe::read(&mut r).await.unwrap(), (FRAME, vec![1; 60]));
        pipe::write(&w, FRAME, &[2; 60]).await.unwrap();
        assert_eq!(computer.delivered.recv().await.unwrap(), vec![2; 60]);
        assert!(!computer.dropped.load(Ordering::SeqCst));
        drop((r, w));
        task.await.unwrap();
        assert!(computer.dropped.load(Ordering::SeqCst));
    }

    #[tokio::test]
    async fn a_good_config_sets_the_adapter_then_routes_pass_the_checks() {
        let (fake, computer) = fake();
        let ((r, w), _stop, task) = connect(fake).await;
        for line in [
            CONFIG,
            br#"{"alias":"192.168.1.101","via":"10.78.42.2"}"#,
            br#"{"alias":"8.8.8.8","via":"10.78.42.2"}"#,
            br#"{"alias":"192.168.1.101","via":null}"#,
        ] {
            pipe::write(&w, CONTROL, line).await.unwrap();
        }
        drop((r, w));
        task.await.unwrap();
        assert_eq!(
            *computer.log.lock().unwrap(),
            [
                "10.78.42.3/24 mtu 1100",
                "metric 1",
                "private",
                "route 192.168.1.101 via 10.78.42.2",
                "unroute 192.168.1.101",
            ]
        );
        assert!(computer.dropped.load(Ordering::SeqCst));
    }

    #[tokio::test]
    async fn a_bad_config_is_refused_and_ends_the_room() {
        let (fake, computer) = fake();
        let ((mut r, w), _stop, task) = connect(fake).await;
        let bad = br#"{"address":"192.168.1.3","prefix":24,"mtu":1100}"#;
        pipe::write(&w, CONTROL, bad).await.unwrap();
        let answer = pipe::read(&mut r).await.unwrap();
        assert_eq!(answer, (CONTROL, br#"{"error":"config"}"#.to_vec()));
        task.await.unwrap();
        assert!(computer.log.lock().unwrap().is_empty());
        assert!(computer.dropped.load(Ordering::SeqCst));
    }

    #[tokio::test]
    async fn stopping_the_service_ends_the_room() {
        let (fake, computer) = fake();
        let (_room, stop, task) = connect(fake).await;
        stop.send(true).unwrap();
        task.await.unwrap();
        assert!(computer.dropped.load(Ordering::SeqCst));
    }
}
