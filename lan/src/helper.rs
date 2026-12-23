//! The helper's privileges (LN2) and the room it runs.
//!
//! - Unix: set up as root, then fork. The child drops to the user and runs
//!   the room; the parent keeps root only to configure the interface once, to
//!   route the other players' addresses (LN13), and to remove the interface
//!   when the child is gone.
//! - Windows (windows-rooms WR3): the app starts this as the user. The
//!   service holds the adapter and does the parent's part; the room reaches
//!   it through a pipe.

use std::{
    collections::{HashMap, HashSet},
    io::{Read, Write},
    net::Ipv4Addr,
    process::ExitCode,
    sync::{Arc, Mutex, RwLock},
    time::Duration,
};

use tokio::{
    io::{AsyncBufReadExt, BufReader as AsyncBufReader},
    sync::{mpsc, watch},
    time::timeout,
};

use crate::{
    alias,
    cmd::{self, Command, Event},
    iface::Iface,
    parent::{Config, Route},
    room::{self, Ctx, MAX_PLAYERS},
    subnet,
};

pub fn emit(event: &Event) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(
        out,
        "{}",
        serde_json::to_string(event).expect("events serialize")
    );
    let _ = out.flush();
}

pub fn run() -> ExitCode {
    match setup() {
        Ok(code) => code,
        Err(error) => {
            emit(&Event::Error { error });
            ExitCode::FAILURE
        }
    }
}

/// The first command, `open` or `join`, read byte by byte so nothing meant
/// for later is left in a buffer here (on Unix, the child's).
fn first_command() -> Result<Command, String> {
    let mut line = Vec::new();
    let mut byte = [0u8];
    let mut stdin = std::io::stdin().lock();
    while line.len() <= cmd::MAX_LINE {
        match stdin.read(&mut byte) {
            Ok(1) if byte[0] == b'\n' => {
                let line = String::from_utf8(line).map_err(|_| "utf-8".to_string())?;
                let first = cmd::parse(&line)?;
                if !matches!(first, Command::Open { .. } | Command::Join { .. }) {
                    return Err("open-or-join-first".into());
                }
                return Ok(first);
            }
            Ok(1) => line.push(byte[0]),
            _ => return Err("no command".into()),
        }
    }
    Err("line too long".into())
}

/// What the room's interface and [serve] share.
#[derive(Default)]
struct Shared {
    /// The bottles' UDP ports, from Bodega's `ports` command (LN7).
    ports: Arc<RwLock<HashSet<u16>>>,
    /// This player's room address, once the room gives it.
    address: Arc<Mutex<Option<Ipv4Addr>>>,
    table: Arc<Mutex<alias::Table>>,
}

#[cfg(unix)]
mod unix {
    use std::{
        collections::HashSet,
        fs::File,
        io::{BufRead, BufReader, Read, Write},
        net::Ipv4Addr,
        os::fd::{FromRawFd, OwnedFd},
        process::ExitCode,
        sync::Arc,
    };

    use tokio::sync::mpsc;
    use tun_rs::{AsyncDevice, SyncDevice};

    use super::{Shared, emit, first_command, serve};
    use crate::{
        alias::Aliased,
        capture::{self, Capture, Guarded},
        cmd::{Command, Event},
        parent::{self, Routes},
        platform, subnet,
    };

    pub fn setup() -> Result<ExitCode, String> {
        // Nothing from the caller's environment; a fixed PATH for ifconfig and ip.
        for (key, _) in std::env::vars_os() {
            // SAFETY: still single-threaded.
            unsafe { std::env::remove_var(key) };
        }
        // SAFETY: still single-threaded.
        unsafe { std::env::set_var("PATH", "/usr/bin:/bin:/usr/sbin:/sbin") };
        // SAFETY: plain getters.
        let (uid, gid, euid) = unsafe { (libc::getuid(), libc::getgid(), libc::geteuid()) };
        if uid == 0 {
            return Err("run-as-user".into());
        }
        if euid != 0 {
            return Err("not-installed".into());
        }
        let first = first_command()?;
        let lock = platform::lock()?;
        platform::remove_leftovers();
        let (device, name) = platform::create().map_err(|e| format!("iface: {e}"))?;
        let mac = device.mac_address().map_err(|e| format!("iface: {e}"))?;
        // LN7: with a tunnel as the default route (a VPN), 255.255.255.255 can't
        // go out at all, so it goes to the room's interface instead and there is
        // nothing to capture.
        let tunnel = platform::default_interface().is_some_and(|i| !subnet::broadcasts(&i));
        let capture = if tunnel { None } else { capture::open().ok() };
        let mut fds = [0; 2];
        // SAFETY: pipe fills two descriptors.
        if unsafe { libc::pipe(fds.as_mut_ptr()) } != 0 {
            return Err("pipe".into());
        }
        // SAFETY: fresh descriptors from pipe, each owned once.
        let (read, write) = unsafe { (OwnedFd::from_raw_fd(fds[0]), OwnedFd::from_raw_fd(fds[1])) };
        let _ = std::io::stdout().flush();
        // SAFETY: no other thread exists yet.
        match unsafe { libc::fork() } {
            -1 => Err("fork".into()),
            0 => {
                drop((read, lock));
                child(
                    first,
                    device,
                    name,
                    mac,
                    capture,
                    File::from(write),
                    uid,
                    gid,
                )
            }
            pid => {
                drop((write, capture));
                Ok(parent(pid, File::from(read), device, lock, &name, tunnel))
            }
        }
    }

    /// Routes through `route` (Mac) or `ip route` (Linux) on [0], the room's
    /// interface.
    struct System<'a>(&'a str);

    impl Routes for System<'_> {
        fn route_alias(&self, alias: Ipv4Addr, via: Ipv4Addr, again: bool) {
            platform::route_alias(alias, via, self.0, again);
        }
        fn unroute_alias(&self, alias: Ipv4Addr) {
            platform::unroute_alias(alias, self.0);
        }
        fn routed_by_default(&self, alias: Ipv4Addr) -> bool {
            platform::routed_by_default(alias)
        }
    }

    fn parent(
        pid: libc::pid_t,
        config: File,
        device: SyncDevice,
        lock: File,
        iface: &str,
        tunnel: bool,
    ) -> ExitCode {
        // Ctrl-C and the like stop the child; this side always cleans up.
        // SAFETY: setting signal dispositions to ignore.
        unsafe {
            libc::signal(libc::SIGINT, libc::SIG_IGN);
            libc::signal(libc::SIGTERM, libc::SIG_IGN);
            libc::signal(libc::SIGHUP, libc::SIG_IGN);
        }
        let mut reader = BufReader::new(config);
        let mut line = String::new();
        let mut configured = false;
        let mut room = None;
        let mut routed = HashSet::new();
        loop {
            line.clear();
            match reader.by_ref().take(256).read_line(&mut line) {
                Ok(0) | Err(_) => break,
                Ok(_) if configured => {
                    if let Some(own) = room {
                        parent::apply_route(&line, own, &mut routed, &System(iface));
                    }
                }
                Ok(_) => {
                    configured = true;
                    match configure(&device, &line) {
                        Err(error) => emit(&Event::Error { error }),
                        Ok(own) => {
                            room = Some(own);
                            // ponytail: set once at the start; a VPN switched on
                            // or off mid-room needs the room reopened.
                            if tunnel {
                                platform::route_broadcasts(iface);
                            }
                        }
                    }
                }
            }
        }
        let mut status = 0;
        // SAFETY: waits for our own child.
        unsafe { libc::waitpid(pid, &mut status, 0) };
        drop(device); // removes the interface
        drop(lock);
        if libc::WIFEXITED(status) && libc::WEXITSTATUS(status) == 0 {
            ExitCode::SUCCESS
        } else {
            ExitCode::FAILURE
        }
    }

    /// Sets the room's address, which it returns, and MTU on the interface.
    fn configure(device: &SyncDevice, line: &str) -> Result<Ipv4Addr, String> {
        let config = parent::parse_config(line)?;
        device
            .set_network_address(config.address, config.prefix, None)
            .map_err(|e| format!("config: {e}"))?;
        device
            .set_mtu(config.mtu)
            .map_err(|e| format!("config: {e}"))?;
        Ok(config.address)
    }

    fn drop_privileges(uid: libc::uid_t, gid: libc::gid_t) -> Result<(), String> {
        // SAFETY: plain credential calls, each checked.
        unsafe {
            if libc::setgroups(0, std::ptr::null()) != 0
                || libc::setgid(gid) != 0
                || libc::setuid(uid) != 0
            {
                return Err("drop-privileges".into());
            }
            if libc::setuid(0) == 0 || libc::geteuid() == 0 || libc::getegid() == 0 && gid != 0 {
                return Err("still-root".into());
            }
        }
        Ok(())
    }

    #[allow(clippy::too_many_arguments)]
    fn child(
        first: Command,
        device: SyncDevice,
        name: String,
        mac: [u8; 6],
        capture: Option<Capture>,
        mut config: File,
        uid: libc::uid_t,
        gid: libc::gid_t,
    ) -> ! {
        if let Err(error) = drop_privileges(uid, gid) {
            emit(&Event::Error { error });
            std::process::exit(1);
        }
        let shared = Shared::default();
        let (captured, captured_rx) = mpsc::channel(64);
        if let Some(capture) = capture {
            let (own, address, ports) = (capture.own, shared.address.clone(), shared.ports.clone());
            std::thread::spawn(move || {
                capture.run(|frame| {
                    let Some(address) = *address.lock().unwrap() else {
                        return;
                    };
                    if capture::keep(frame, own, &ports.read().unwrap())
                        && let Some(frame) = capture::rewrite(frame, mac, address)
                    {
                        let _ = captured.blocking_send(frame);
                    }
                })
            });
        }
        let runtime = tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .build()
            .expect("a runtime");
        let code = runtime.block_on(async move {
            let iface = match AsyncDevice::new(device) {
                Ok(inner) => Arc::new(Aliased {
                    inner: Guarded {
                        inner,
                        ports: shared.ports.clone(),
                        address: shared.address.clone(),
                    },
                    table: shared.table.clone(),
                    ports: Some(shared.ports.clone()),
                }),
                Err(e) => {
                    emit(&Event::Error {
                        error: format!("iface: {e}"),
                    });
                    return 1;
                }
            };
            let control = move |line: String| {
                let _ = writeln!(config, "{line}");
            };
            serve(first, iface, name, shared, captured_rx, control).await
        });
        std::process::exit(code)
    }
}

#[cfg(unix)]
use unix::setup;

#[cfg(windows)]
fn setup() -> Result<ExitCode, String> {
    use crate::{
        alias::Aliased,
        pipe::{self, PipeIface},
        service,
    };
    use tokio::sync::Mutex as AsyncMutex;

    let first = first_command()?;
    let runtime = tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .expect("a runtime");
    let code = runtime.block_on(async move {
        let (name, reader, writer) = service::connect().await?;
        let shared = Shared::default();
        let writer = Arc::new(AsyncMutex::new(writer));
        let iface = Arc::new(Aliased {
            inner: PipeIface {
                reader: AsyncMutex::new(reader),
                writer: writer.clone(),
                // ponytail: without its adapter the room can't go on; the
                // members see the host lost, as if the computer went away.
                lost: Box::new(|error| {
                    emit(&Event::Error { error });
                    std::process::exit(1);
                }),
            },
            table: shared.table.clone(),
            ports: None,
        });
        // Control lines go out in order, by one task.
        let (lines, mut rx) = mpsc::unbounded_channel::<String>();
        tokio::spawn(async move {
            while let Some(line) = rx.recv().await {
                if pipe::write(&writer, pipe::CONTROL, line.as_bytes())
                    .await
                    .is_err()
                {
                    break;
                }
            }
        });
        // Nothing is captured on Windows (WR5).
        let (_, captured_rx) = mpsc::channel(1);
        let control = move |line: String| {
            let _ = lines.send(line);
        };
        Ok::<_, String>(serve(first, iface, name, shared, captured_rx, control).await)
    })?;
    Ok(if code == 0 {
        ExitCode::SUCCESS
    } else {
        ExitCode::FAILURE
    })
}

/// Runs the room on [iface], whose name is [name]. [control] takes what goes
/// to the privileged side: the room's address once, then the routes (LN13).
async fn serve<I: Iface>(
    first: Command,
    iface: Arc<I>,
    name: String,
    shared: Shared,
    captured: mpsc::Receiver<Vec<u8>>,
    mut control: impl FnMut(String) + Send + 'static,
) -> i32 {
    // ponytail: read once; a VPN switched on mid-room needs the room reopened.
    let aliases = alias::own(&name);
    let mine: Vec<Ipv4Addr> = subnet::local_networks()
        .into_iter()
        .map(|(a, _)| a)
        .collect();
    emit(&Event::Iface { name });
    let (events, mut events_rx) = mpsc::unbounded_channel();
    let (leave, leave_rx) = watch::channel(false);

    // Events go out; the room's address also goes to the privileged side,
    // once, and then the other players' aliases to route (LN13).
    let (address, table) = (shared.address.clone(), shared.table.clone());
    let printer = tokio::spawn(async move {
        let mut current = HashMap::new();
        while let Some(event) = events_rx.recv().await {
            if let Event::Players { players } = &event
                && let Some(me) = *address.lock().unwrap()
            {
                let routes = alias::routes(players, me, &mine);
                let gone = current.keys().filter(|a| !routes.contains_key(*a));
                let lines = gone
                    .map(|a| Route {
                        alias: *a,
                        via: None,
                    })
                    .chain(
                        routes
                            .iter()
                            .filter(|(a, via)| current.get(*a) != Some(*via))
                            .map(|(a, via)| Route {
                                alias: *a,
                                via: Some(*via),
                            }),
                    );
                for route in lines.collect::<Vec<_>>() {
                    control(serde_json::to_string(&route).unwrap());
                }
                table.lock().unwrap().set(routes.clone());
                current = routes;
            }
            if let Event::Opened {
                address: a,
                prefix,
                mtu,
                ..
            }
            | Event::Joined {
                address: a,
                prefix,
                mtu,
            } = &event
                && let Ok(ip) = a.parse::<Ipv4Addr>()
                && address.lock().unwrap().replace(ip).is_none()
            {
                control(
                    serde_json::to_string(&Config {
                        address: ip,
                        prefix: *prefix,
                        mtu: *mtu,
                    })
                    .unwrap(),
                );
            }
            emit(&event);
        }
    });

    // Bodega's commands; the end of standard input, or Ctrl-C, leaves.
    let (l, p) = (leave.clone(), shared.ports.clone());
    tokio::spawn(async move {
        let mut lines = AsyncBufReader::new(tokio::io::stdin()).lines();
        while let Ok(Some(line)) = lines.next_line().await {
            match cmd::parse(&line) {
                Ok(Command::Leave) => break,
                Ok(Command::Ports { udp }) => *p.write().unwrap() = udp.into_iter().collect(),
                _ => {}
            }
        }
        let _ = l.send(true);
    });
    let l = leave.clone();
    tokio::spawn(async move {
        let _ = tokio::signal::ctrl_c().await;
        let _ = l.send(true);
    });

    let ctx = Ctx {
        iface,
        events: events.clone(),
        captured,
        leave: leave_rx,
        aliases,
    };
    let result = match first {
        Command::Open { name, relay } => open(&name, &relay, ctx).await,
        Command::Join { name, code } => join(&name, &code, ctx).await,
        _ => Ok(()),
    };
    if let Err(e) = &result {
        let _ = events.send(Event::Error {
            error: e.to_string(),
        });
    }
    drop(events);
    let _ = printer.await;
    i32::from(result.is_err())
}

async fn open<I: Iface>(name: &str, relay: &str, ctx: Ctx<I>) -> anyhow::Result<()> {
    let relay = relay.parse().map_err(|_| anyhow::anyhow!("bad-relay"))?;
    let ep = room::endpoint(Some(relay)).await?;
    if timeout(Duration::from_secs(15), ep.online()).await.is_err() {
        ep.close().await;
        anyhow::bail!("relay");
    }
    let addr = ep.addr();
    let subnet = subnet::choose(&subnet::local_networks(), rand::random)
        .ok_or_else(|| anyhow::anyhow!("no-subnet"))?;
    room::host(ep, addr, name, subnet, ctx, MAX_PLAYERS).await
}

async fn join<I: Iface>(name: &str, code: &str, ctx: Ctx<I>) -> anyhow::Result<()> {
    let relay = room::Code::decode(code).and_then(|c| c.addr.relay_urls().next().cloned());
    let ep = room::endpoint(relay).await?;
    let networks = subnet::local_networks();
    room::join(ep, code, name, ctx, |n| subnet::overlaps(n, &networks)).await
}
