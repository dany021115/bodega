//! The helper's privileges (LN2). Set up as root, then fork: the child drops
//! to the user and runs the room; the parent keeps root only to configure the
//! interface once and to remove it when the child is gone.

use std::{
    collections::HashSet,
    fs::File,
    io::{BufRead, BufReader, Read, Write},
    net::Ipv4Addr,
    os::fd::{FromRawFd, OwnedFd},
    process::ExitCode,
    sync::{Arc, Mutex, RwLock},
    time::Duration,
};

use serde::{Deserialize, Serialize};
use tokio::{
    io::{AsyncBufReadExt, BufReader as AsyncBufReader},
    sync::{mpsc, watch},
    time::timeout,
};
use tun_rs::{AsyncDevice, SyncDevice};

use crate::{
    capture::{self, Capture, Guarded},
    cmd::{self, Command, Event},
    platform,
    room::{self, Ctx, MAX_PLAYERS},
    subnet,
};

/// What the child tells the parent once it knows the room's address.
#[derive(Serialize, Deserialize)]
struct Config {
    address: Ipv4Addr,
    prefix: u8,
    mtu: u16,
}

fn emit(event: &Event) {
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

fn setup() -> Result<ExitCode, String> {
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
    let first = cmd::parse(&read_line_unbuffered()?)?;
    if !matches!(first, Command::Open { .. } | Command::Join { .. }) {
        return Err("open-or-join-first".into());
    }
    let lock = platform::lock()?;
    platform::remove_leftovers();
    let (device, name) = platform::create().map_err(|e| format!("iface: {e}"))?;
    let mac = device.mac_address().map_err(|e| format!("iface: {e}"))?;
    // LN7: with a tunnel as the default route (a VPN), 255.255.255.255 can't
    // go out at all, so it goes to the room's interface instead and there is
    // nothing to capture.
    let tunnel = platform::default_interface().is_some_and(|i| !subnet::broadcasts(&i));
    let capture = if tunnel { None } else { capture::open().ok() };
    let route = tunnel.then(|| name.clone());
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
            Ok(parent(pid, File::from(read), device, lock, route))
        }
    }
}

/// The first command, read byte by byte so nothing meant for the child is
/// left in a buffer here.
fn read_line_unbuffered() -> Result<String, String> {
    let mut line = Vec::new();
    let mut byte = [0u8];
    let mut stdin = std::io::stdin().lock();
    while line.len() <= cmd::MAX_LINE {
        match stdin.read(&mut byte) {
            Ok(1) if byte[0] == b'\n' => {
                return String::from_utf8(line).map_err(|_| "utf-8".into());
            }
            Ok(1) => line.push(byte[0]),
            _ => return Err("no command".into()),
        }
    }
    Err("line too long".into())
}

fn parent(
    pid: libc::pid_t,
    config: File,
    device: SyncDevice,
    lock: File,
    route: Option<String>,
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
    loop {
        line.clear();
        match reader.by_ref().take(256).read_line(&mut line) {
            Ok(0) | Err(_) => break,
            Ok(_) if configured => {}
            Ok(_) => {
                configured = true;
                match configure(&device, &line) {
                    Err(error) => emit(&Event::Error { error }),
                    // ponytail: set once at the start; a VPN switched on or
                    // off mid-room needs the room reopened.
                    Ok(()) => route
                        .iter()
                        .for_each(|name| platform::route_broadcasts(name)),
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

/// The child's one line, only if it is a room address.
fn parse_config(line: &str) -> Result<Config, String> {
    let config: Config = serde_json::from_str(line).map_err(|_| "config".to_string())?;
    let [a, b, _, host] = config.address.octets();
    let room = [a, b] == [10, 78] && (1..255).contains(&host);
    if !room || config.prefix != subnet::PREFIX || !(576..=1500).contains(&config.mtu) {
        return Err("config".into());
    }
    Ok(config)
}

fn configure(device: &SyncDevice, line: &str) -> Result<(), String> {
    let config = parse_config(line)?;
    device
        .set_network_address(config.address, config.prefix, None)
        .map_err(|e| format!("config: {e}"))?;
    device
        .set_mtu(config.mtu)
        .map_err(|e| format!("config: {e}"))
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
    config: File,
    uid: libc::uid_t,
    gid: libc::gid_t,
) -> ! {
    if let Err(error) = drop_privileges(uid, gid) {
        emit(&Event::Error { error });
        std::process::exit(1);
    }
    let runtime = tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .expect("a runtime");
    let code = runtime.block_on(serve(first, device, name, mac, capture, config));
    std::process::exit(code)
}

async fn serve(
    first: Command,
    device: SyncDevice,
    name: String,
    mac: [u8; 6],
    capture: Option<Capture>,
    mut config: File,
) -> i32 {
    let ports = Arc::new(RwLock::new(HashSet::<u16>::new()));
    let room_address = Arc::new(Mutex::new(None::<Ipv4Addr>));
    let iface = match AsyncDevice::new(device) {
        Ok(inner) => Arc::new(Guarded {
            inner,
            ports: ports.clone(),
            address: room_address.clone(),
        }),
        Err(e) => {
            emit(&Event::Error {
                error: format!("iface: {e}"),
            });
            return 1;
        }
    };
    emit(&Event::Iface { name });
    let (events, mut events_rx) = mpsc::unbounded_channel();
    let (leave, leave_rx) = watch::channel(false);
    let (captured, captured_rx) = mpsc::channel(64);

    // Events go out; the room's address also goes to the parent, once.
    let address = room_address.clone();
    let printer = tokio::spawn(async move {
        while let Some(event) = events_rx.recv().await {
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
                let line = serde_json::to_string(&Config {
                    address: ip,
                    prefix: *prefix,
                    mtu: *mtu,
                })
                .unwrap();
                let _ = writeln!(config, "{line}");
            }
            emit(&event);
        }
    });

    // Bodega's commands; the end of standard input, or Ctrl-C, leaves.
    let (l, p) = (leave.clone(), ports.clone());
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

    if let Some(capture) = capture {
        let own = capture.own;
        std::thread::spawn(move || {
            capture.run(|frame| {
                let Some(address) = *room_address.lock().unwrap() else {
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

    let ctx = Ctx {
        iface,
        events: events.clone(),
        captured: captured_rx,
        leave: leave_rx,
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

async fn open(name: &str, relay: &str, ctx: Ctx<Guarded<AsyncDevice>>) -> anyhow::Result<()> {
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

async fn join(name: &str, code: &str, ctx: Ctx<Guarded<AsyncDevice>>) -> anyhow::Result<()> {
    let relay = room::Code::decode(code).and_then(|c| c.addr.relay_urls().next().cloned());
    let ep = room::endpoint(relay).await?;
    let networks = subnet::local_networks();
    room::join(ep, code, name, ctx, |n| subnet::overlaps(n, &networks)).await
}

#[cfg(test)]
mod tests {
    use super::parse_config;

    #[test]
    fn the_parent_takes_only_a_room_address() {
        assert!(parse_config(r#"{"address":"10.78.42.3","prefix":24,"mtu":1100}"#).is_ok());
        for line in [
            r#"{"address":"192.168.1.3","prefix":24,"mtu":1100}"#,
            r#"{"address":"10.78.42.255","prefix":24,"mtu":1100}"#,
            r#"{"address":"10.78.42.3","prefix":8,"mtu":1100}"#,
            r#"{"address":"10.78.42.3","prefix":24,"mtu":9000}"#,
            r#"{"address":"10.78.42.3","prefix":24}"#,
            "ifconfig en0 down",
        ] {
            assert!(parse_config(line).is_err(), "{line}");
        }
    }
}
