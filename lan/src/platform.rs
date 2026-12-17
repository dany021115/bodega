//! The room's interface on each system (LN3), and what needs root around it.

use std::{ffi::CString, fs::File, io, process::Command};

use tun_rs::{DeviceBuilder, Layer, SyncDevice};

use crate::room::MTU;

/// Whether an interface named [name] exists.
fn exists(name: &str) -> bool {
    let Ok(name) = CString::new(name) else {
        return false;
    };
    // SAFETY: a NUL-terminated name.
    unsafe { libc::if_nametoindex(name.as_ptr()) != 0 }
}

/// One room per computer: a lock held while the helper runs. Root-owned, in
/// a folder only root writes.
pub fn lock() -> Result<File, String> {
    use std::os::fd::AsRawFd;
    let path = if cfg!(target_os = "macos") {
        "/var/run/bodega-lan.lock"
    } else {
        "/run/bodega-lan.lock"
    };
    let file = File::options()
        .create(true)
        .write(true)
        .truncate(false)
        .open(path)
        .map_err(|e| format!("lock: {e}"))?;
    // SAFETY: flock on an open file.
    if unsafe { libc::flock(file.as_raw_fd(), libc::LOCK_EX | libc::LOCK_NB) } != 0 {
        return Err("busy".into());
    }
    Ok(file)
}

#[cfg(target_os = "macos")]
mod sys {
    use super::*;

    /// The pairs tried, `feth7800`/`feth7801` to `feth7898`/`feth7899`.
    fn pairs() -> impl Iterator<Item = (String, String)> {
        (7800..7900)
            .step_by(2)
            .map(|n| (format!("feth{n}"), format!("feth{}", n + 1)))
    }

    pub fn remove_leftovers() {
        for (a, b) in pairs() {
            for name in [a, b] {
                if exists(&name) {
                    let _ = Command::new("ifconfig").args([&name, "destroy"]).status();
                }
            }
        }
    }

    pub fn create() -> io::Result<(SyncDevice, String)> {
        let mut last = io::Error::other("no free feth pair");
        for (name, peer) in pairs() {
            if exists(&name) || exists(&peer) {
                continue;
            }
            let built = DeviceBuilder::new()
                .name(&name)
                .layer(Layer::L2)
                .mtu(MTU)
                .with(|b| {
                    b.peer_feth(&peer);
                })
                .enable(true)
                .build_sync();
            match built {
                Ok(device) => return Ok((device, name)),
                Err(e) => last = e,
            }
        }
        Err(last)
    }

    /// Limited broadcasts go out [name] (LN7), replacing the system's host
    /// route to a tunnel, which refuses them. The kernel drops ours with the
    /// interface. Output captured: standard output is Bodega's events.
    pub fn route_broadcasts(name: &str) {
        let host = ["-host", "255.255.255.255"];
        let _ = Command::new("route")
            .args(["-n", "delete"])
            .args(host)
            .output();
        let _ = Command::new("route")
            .args(["-n", "add"])
            .args(host)
            .args(["-interface", name])
            .output();
    }

    pub fn default_interface() -> Option<String> {
        let out = Command::new("route")
            .args(["-n", "get", "default"])
            .output()
            .ok()?;
        String::from_utf8_lossy(&out.stdout).lines().find_map(|l| {
            l.trim()
                .strip_prefix("interface:")
                .map(|i| i.trim().to_string())
        })
    }
}

#[cfg(target_os = "linux")]
mod sys {
    use super::*;

    fn names() -> impl Iterator<Item = String> {
        (0..10).map(|n| format!("bodega{n}"))
    }

    /// A `bodegaN` that is a TUN/TAP device, left by a helper that died.
    pub fn remove_leftovers() {
        for name in names() {
            if std::path::Path::new(&format!("/sys/class/net/{name}/tun_flags")).exists() {
                let _ = Command::new("ip").args(["link", "delete", &name]).status();
            }
        }
    }

    pub fn create() -> io::Result<(SyncDevice, String)> {
        let mut last = io::Error::other("no free name");
        for name in names() {
            if exists(&name) {
                continue;
            }
            match DeviceBuilder::new()
                .name(&name)
                .layer(Layer::L2)
                .mtu(MTU)
                .enable(true)
                .build_sync()
            {
                Ok(device) => return Ok((device, name)),
                Err(e) => last = e,
            }
        }
        Err(last)
    }

    /// Limited broadcasts go out [name] (LN7), not into a tunnel. The kernel
    /// drops the route with the interface. Output captured: standard output
    /// is Bodega's events.
    pub fn route_broadcasts(name: &str) {
        let _ = Command::new("ip")
            .args(["route", "replace", "255.255.255.255/32", "dev", name])
            .output();
    }

    /// The interface of the default route, from `/proc/net/route`.
    pub fn default_interface() -> Option<String> {
        let table = std::fs::read_to_string("/proc/net/route").ok()?;
        table.lines().skip(1).find_map(|line| {
            let fields: Vec<&str> = line.split_whitespace().collect();
            (fields.get(1) == Some(&"00000000")).then(|| fields[0].to_string())
        })
    }
}

pub use sys::{create, default_interface, remove_leftovers, route_broadcasts};
