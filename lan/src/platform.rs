//! The room's interface on each system (LN3), and what needs root around it.

#[cfg(unix)]
use std::{ffi::CString, fs::File};
use std::{io, net::Ipv4Addr, process::Command};

use tun_rs::{DeviceBuilder, Layer, SyncDevice};

#[cfg(unix)]
use crate::room::MTU;

/// Whether a best route's prefix length is a default route's: 0, or 1 for a
/// VPN's halves (LN13, windows-rooms WR6).
#[cfg_attr(not(windows), allow(dead_code))]
pub fn default_prefix(length: u8) -> bool {
    length <= 1
}

/// Whether an interface named [name] exists.
#[cfg(unix)]
fn exists(name: &str) -> bool {
    let Ok(name) = CString::new(name) else {
        return false;
    };
    // SAFETY: a NUL-terminated name.
    unsafe { libc::if_nametoindex(name.as_ptr()) != 0 }
}

/// One room per computer: a lock held while the helper runs. Root-owned, in
/// a folder only root writes.
#[cfg(unix)]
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

    /// Routes [alias] to the room's player at [via] (LN13); [again] when
    /// it routes it already.
    pub fn route_alias(alias: Ipv4Addr, via: Ipv4Addr, _iface: &str, again: bool) {
        let (alias, via) = (alias.to_string(), via.to_string());
        if again {
            let _ = Command::new("route")
                .args(["-n", "delete", "-host", &alias])
                .output();
        }
        let _ = Command::new("route")
            .args(["-n", "add", "-host", &alias, &via])
            .output();
    }

    pub fn unroute_alias(alias: Ipv4Addr, _iface: &str) {
        let _ = Command::new("route")
            .args(["-n", "delete", "-host", &alias.to_string()])
            .output();
    }

    /// Whether this computer reaches [a] only by a default route: its own,
    /// or a VPN's halves (LN13).
    pub fn routed_by_default(a: Ipv4Addr) -> bool {
        Command::new("route")
            .args(["-n", "get", &a.to_string()])
            .output()
            .is_ok_and(|out| default_only(&String::from_utf8_lossy(&out.stdout)))
    }

    /// `route -n get`'s answer names a default route: its mask is `default`
    /// or a VPN's `128.0.0.0`. A host route, or a network's, is not.
    pub fn default_only(route_get: &str) -> bool {
        route_get
            .lines()
            .find_map(|l| l.trim().strip_prefix("mask:"))
            .is_some_and(|mask| matches!(mask.trim(), "default" | "128.0.0.0"))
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

    /// Routes [alias] to the room's player at [via] (LN13).
    pub fn route_alias(alias: Ipv4Addr, via: Ipv4Addr, iface: &str, _again: bool) {
        let _ = Command::new("ip")
            .args(["route", "replace", &format!("{alias}/32")])
            .args(["via", &via.to_string(), "dev", iface])
            .output();
    }

    pub fn unroute_alias(alias: Ipv4Addr, iface: &str) {
        let _ = Command::new("ip")
            .args(["route", "del", &format!("{alias}/32"), "dev", iface])
            .output();
    }

    /// Whether this computer reaches [a] only by a default route, in any
    /// table: its own, a VPN's own table's, or a VPN's halves (LN13).
    pub fn routed_by_default(a: Ipv4Addr) -> bool {
        Command::new("ip")
            .args([
                "-4",
                "route",
                "show",
                "table",
                "all",
                "match",
                &a.to_string(),
            ])
            .args(["type", "unicast"])
            .output()
            .is_ok_and(|out| {
                out.status.success() && default_only(&String::from_utf8_lossy(&out.stdout))
            })
    }

    /// Every route `ip route show match` lists is a default one.
    pub fn default_only(show: &str) -> bool {
        show.lines()
            .filter_map(|l| l.split_whitespace().next())
            .all(|to| matches!(to, "default" | "0.0.0.0/1" | "128.0.0.0/1"))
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
    fn only_default_routes_leave_an_alias_free() {
        // Mullvad: its own table's default, and the main one's.
        let mullvad = "default via 192.168.1.1 dev wlan0 proto dhcp metric 600\n\
                       default dev wg0-mullvad table 1836018789 proto static\n";
        assert!(default_only(mullvad));
        assert!(default_only("0.0.0.0/1 via 10.8.0.1 dev tun0\n"));
        // Its own network, a bridge's, a host route: never taken.
        let lan = "default via 192.168.1.1 dev wlan0\n\
                   192.168.1.0/24 dev wlan0 proto kernel scope link src 192.168.1.101\n";
        assert!(!default_only(lan));
        assert!(!default_only(
            "172.18.0.0/16 dev kiri1 proto kernel scope link\n"
        ));
        assert!(!default_only(
            "10.64.0.1 dev wg0-mullvad table 1836018789\n"
        ));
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

/// Windows (windows-rooms WR4, WR6): the service holds the adapter, so there
/// is no lock, no leftovers to remove (`tun-rs` reuses an adapter of the same
/// name and removes it on drop) and no broadcast route (the metric does it).
#[cfg(windows)]
mod sys {
    use super::*;
    use std::time::Duration;
    use windows_sys::Win32::Foundation::ERROR_FILE_NOT_FOUND;

    pub const NAME: &str = "Bodega room";

    /// Without the MTU: `tun-rs`' `mtu` sets IPv6's too, and Windows refuses
    /// one under 1280 (error 87). The room's config line sets IPv4's.
    ///
    /// Just after Windows makes an adapter, it may not find it yet (error 2,
    /// seen on a first install): tried again, up to 10 times.
    pub fn create() -> io::Result<(SyncDevice, String)> {
        let mut tries = 0;
        loop {
            let made = DeviceBuilder::new()
                .name(NAME)
                .layer(Layer::L2)
                .enable(true)
                .build_sync();
            match made {
                Ok(device) => return Ok((device, NAME.to_string())),
                Err(e) if e.raw_os_error() == Some(ERROR_FILE_NOT_FOUND as i32) && tries < 10 => {
                    tries += 1;
                    std::thread::sleep(Duration::from_secs(1));
                }
                Err(e) => return Err(e),
            }
        }
    }

    /// Marks the adapter's network Private (WR4), in its own thread. Windows
    /// refuses while it is still identifying the network, which can take
    /// minutes: tried every second until it is done, the adapter goes, or
    /// 10 minutes pass.
    pub fn set_private(index: u32) {
        std::thread::spawn(move || {
            let _ = Command::new("powershell.exe")
                .args(["-NoProfile", "-NonInteractive", "-Command"])
                .arg(format!(
                    "$end = (Get-Date).AddMinutes(10); \
                     while ((Get-Date) -lt $end) {{ \
                     try {{ Set-NetConnectionProfile -InterfaceIndex {index} \
                     -NetworkCategory Private -ErrorAction Stop; exit }} catch {{ }}; \
                     if (-not (Get-NetAdapter -InterfaceIndex {index} \
                     -ErrorAction SilentlyContinue)) {{ exit }}; \
                     Start-Sleep 1 }}"
                ))
                .output();
        });
    }

    /// Routes [alias] to the room's player at [via] (LN13) on the adapter
    /// numbered [index].
    pub fn route_alias(alias: Ipv4Addr, via: Ipv4Addr, index: u32, again: bool) {
        if again {
            unroute_alias(alias, index);
        }
        let _ = Command::new("route.exe")
            .args(["ADD", &alias.to_string(), "MASK", "255.255.255.255"])
            .args([&via.to_string(), "IF", &index.to_string()])
            .output();
    }

    pub fn unroute_alias(alias: Ipv4Addr, _index: u32) {
        let _ = Command::new("route.exe")
            .args(["DELETE", &alias.to_string(), "MASK", "255.255.255.255"])
            .output();
    }

    /// Whether Windows' best route to [a] is a default one (WR6).
    pub fn routed_by_default(a: Ipv4Addr) -> bool {
        use windows_sys::Win32::{
            NetworkManagement::IpHelper::{GetBestRoute2, MIB_IPFORWARD_ROW2},
            Networking::WinSock::{AF_INET, SOCKADDR_INET},
        };
        // SAFETY: all-zero is valid for these C structs; GetBestRoute2 only
        // writes the two out-parameters.
        unsafe {
            let mut destination: SOCKADDR_INET = std::mem::zeroed();
            destination.Ipv4.sin_family = AF_INET;
            destination.Ipv4.sin_addr.S_un.S_addr = u32::from(a).to_be();
            let mut route: MIB_IPFORWARD_ROW2 = std::mem::zeroed();
            let mut source: SOCKADDR_INET = std::mem::zeroed();
            let status = GetBestRoute2(
                std::ptr::null(),
                0,
                std::ptr::null(),
                &destination,
                0,
                &mut route,
                &mut source,
            );
            status == 0 && default_prefix(route.DestinationPrefix.PrefixLength)
        }
    }
}

#[cfg(unix)]
pub use sys::{
    create, default_interface, remove_leftovers, route_alias, route_broadcasts, routed_by_default,
    unroute_alias,
};
#[cfg(windows)]
pub use sys::{create, route_alias, routed_by_default, set_private, unroute_alias};

#[test]
fn only_a_default_or_a_vpns_half_is_a_default_prefix() {
    assert!(default_prefix(0));
    assert!(default_prefix(1));
    assert!(!default_prefix(24));
    assert!(!default_prefix(32));
}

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

    #[test]
    fn only_default_routes_leave_an_alias_free() {
        use super::sys::default_only;
        // What this Mac answered, by Wi-Fi with no VPN, on 2026-12-17.
        let default = "   route to: 10.131.48.216\ndestination: default\n       mask: default\n    gateway: 192.168.8.1\n  interface: en0\n";
        assert!(default_only(default));
        assert!(default_only(
            "destination: 0.0.0.0\n       mask: 128.0.0.0\n  interface: utun4\n"
        ));
        // Its own network, and its router (a host route, with no mask).
        let lan = "destination: 192.168.8.0\n       mask: 255.255.255.0\n  interface: en0\n";
        assert!(!default_only(lan));
        assert!(!default_only(
            "destination: 192.168.8.1\n  interface: en0\n"
        ));
        assert!(!default_only(
            "route: writing to routing socket: not in table\n"
        ));
    }
}
