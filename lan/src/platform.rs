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
    use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};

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

    /// Limited broadcasts go out [name] (LN7), replacing the system's route
    /// for them to a tunnel, which refuses them. Ours is built as configd
    /// builds its own: 255.255.255.255/32, cloning, through the interface's
    /// link. route(8) can't write that address (inet_addr reads it as its
    /// error value), and the kernel refuses it as a host route (EINVAL,
    /// measured 2026-12-16). The kernel drops ours with the interface.
    pub fn route_broadcasts(name: &str) {
        let Ok(c) = CString::new(name) else {
            return;
        };
        // SAFETY: a NUL-terminated name.
        let index = unsafe { libc::if_nametoindex(c.as_ptr()) };
        // SAFETY: a new socket, owned once.
        let fd = unsafe { libc::socket(libc::PF_ROUTE, libc::SOCK_RAW, 0) };
        if index == 0 || fd < 0 {
            return;
        }
        // SAFETY: a fresh descriptor.
        let fd = unsafe { OwnedFd::from_raw_fd(fd) };
        for message in [
            route_message(libc::RTM_DELETE, 0),
            route_message(libc::RTM_ADD, index as u16),
        ] {
            // SAFETY: writes [message]'s own bytes. A failed delete (none
            // there) is fine; the kernel's answer isn't read.
            unsafe { libc::write(fd.as_raw_fd(), message.as_ptr().cast(), message.len()) };
        }
    }

    /// A routing message for 255.255.255.255/32: to the interface numbered
    /// [index], or, with 0, without a gateway (to delete it).
    pub fn route_message(kind: libc::c_int, index: u16) -> Vec<u8> {
        fn bytes<T>(value: &T) -> &[u8] {
            // SAFETY: a plain C struct, read as its own bytes.
            unsafe {
                std::slice::from_raw_parts((value as *const T).cast(), std::mem::size_of::<T>())
            }
        }
        // SAFETY: all-zero is valid for these C structs.
        let (mut header, mut all, mut link): (
            libc::rt_msghdr,
            libc::sockaddr_in,
            libc::sockaddr_dl,
        ) = unsafe { std::mem::zeroed() };
        all.sin_len = std::mem::size_of::<libc::sockaddr_in>() as u8;
        all.sin_family = libc::AF_INET as u8;
        all.sin_addr.s_addr = u32::MAX;
        link.sdl_len = std::mem::size_of::<libc::sockaddr_dl>() as u8;
        link.sdl_family = libc::AF_LINK as u8;
        link.sdl_index = index;
        let gateway = index != 0;
        header.rtm_version = libc::RTM_VERSION as u8;
        header.rtm_type = kind as u8;
        header.rtm_flags = libc::RTF_UP | libc::RTF_STATIC | libc::RTF_CLONING;
        header.rtm_addrs =
            libc::RTA_DST | libc::RTA_NETMASK | if gateway { libc::RTA_GATEWAY } else { 0 };
        header.rtm_seq = 1;
        // Addresses in RTA order: destination, gateway, netmask.
        let mut tail = bytes(&all).to_vec();
        if gateway {
            tail.extend_from_slice(bytes(&link));
        }
        tail.extend_from_slice(bytes(&all));
        header.rtm_msglen = (std::mem::size_of::<libc::rt_msghdr>() + tail.len()) as u16;
        [bytes(&header), &tail].concat()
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

    /// The interface limited broadcasts go out, asking the kernel with the
    /// system's policy routing (a VPN's own table) instead of reading the
    /// main table's default route.
    pub fn default_interface() -> Option<String> {
        let out = Command::new("ip")
            .args(["-4", "route", "get", "255.255.255.255"])
            .output()
            .ok()?;
        if out.status.success() {
            let text = String::from_utf8_lossy(&out.stdout);
            if let Some(dev) = dev_of_route_get(&text) {
                return Some(dev);
            }
        }
        let table = std::fs::read_to_string("/proc/net/route").ok()?;
        table.lines().skip(1).find_map(|line| {
            let fields: Vec<&str> = line.split_whitespace().collect();
            (fields.get(1) == Some(&"00000000")).then(|| fields[0].to_string())
        })
    }

    /// The interface named after `dev` in `ip route get`'s output.
    fn dev_of_route_get(output: &str) -> Option<String> {
        let mut words = output.split_whitespace();
        while let Some(word) = words.next() {
            if word == "dev" {
                return words.next().map(str::to_string);
            }
        }
        None
    }

    #[test]
    fn route_get_names_the_policy_routed_interface() {
        let out = "broadcast 255.255.255.255 dev wg0-mullvad table 1836018789 src 10.131.48.216 uid 1000\n";
        assert_eq!(dev_of_route_get(out), Some("wg0-mullvad".into()));
        assert_eq!(
            dev_of_route_get("RTNETLINK answers: Network is unreachable\n"),
            None
        );
    }
}

pub use sys::{create, default_interface, remove_leftovers, route_broadcasts};

#[cfg(all(test, target_os = "macos"))]
mod tests {
    #[test]
    fn the_broadcast_route_message_is_whole() {
        let header = std::mem::size_of::<libc::rt_msghdr>();
        let add = super::sys::route_message(libc::RTM_ADD, 31);
        assert_eq!(usize::from(u16::from_ne_bytes([add[0], add[1]])), add.len());
        assert_eq!(add.len(), header + 16 + 20 + 16);
        // 255.255.255.255, then the link of interface 31, then the /32 mask.
        assert_eq!(add[header..header + 8], [16, 2, 0, 0, 255, 255, 255, 255]);
        assert_eq!(add[header + 17], libc::AF_LINK as u8);
        assert_eq!(u16::from_ne_bytes([add[header + 18], add[header + 19]]), 31);
        assert_eq!(
            add[header + 36..header + 44],
            [16, 2, 0, 0, 255, 255, 255, 255]
        );
        let delete = super::sys::route_message(libc::RTM_DELETE, 0);
        assert_eq!(delete.len(), header + 32);
    }
}
