//! The game's limited broadcasts into the room (LN7), for engines Bodega
//! can't patch: a Native bottle on the Mac, every bottle on Linux.
//!
//! The capture socket sees this computer's outgoing UDP to 255.255.255.255 on
//! the default interface; [keep] lets through only the sends from the ports
//! Bodega names, and [rewrite] makes each one a broadcast from this player's
//! room address.
//!
//! Windows has no bottles and no capture (windows-rooms WR5): only the pure
//! parts are used there, by [crate::alias].
#![cfg_attr(windows, allow(dead_code))]

use std::{
    collections::HashSet,
    io,
    net::Ipv4Addr,
    sync::{Arc, Mutex, RwLock},
};

use crate::iface::Iface;

const ETHERNET: usize = 14;

/// Classic BPF: IPv4, UDP, to 255.255.255.255. Same layout on macOS
/// (`bpf_insn`) and Linux (`sock_filter`).
pub const FILTER: [(u16, u8, u8, u32); 8] = [
    (0x28, 0, 0, 12),          // ldh [12]: ethertype
    (0x15, 0, 5, 0x0800),      // IPv4, else drop
    (0x30, 0, 0, 23),          // ldb [23]: protocol
    (0x15, 0, 3, 17),          // UDP, else drop
    (0x20, 0, 0, 30),          // ld [30]: destination
    (0x15, 0, 1, 0xffff_ffff), // 255.255.255.255, else drop
    (0x06, 0, 0, 65535),       // accept
    (0x06, 0, 0, 0),           // drop
];

/// Whether [frame] is a whole UDP datagram from [own] to 255.255.255.255,
/// from one of [ports].
pub fn keep(frame: &[u8], own: Ipv4Addr, ports: &HashSet<u16>) -> bool {
    let Some((ip, ihl)) = ipv4(frame) else {
        return false;
    };
    let fragment = u16::from_be_bytes([ip[6], ip[7]]) & 0x3fff != 0;
    ip[9] == 17
        && !fragment
        && ip[12..16] == own.octets()
        && ip[16..20] == [255; 4]
        && ip.len() >= ihl + 8
        && ports.contains(&u16::from_be_bytes([ip[ihl], ip[ihl + 1]]))
}

/// Whether [frame] is IPv4 to 255.255.255.255.
pub fn limited(frame: &[u8]) -> bool {
    ipv4(frame).is_some_and(|(ip, _)| ip[16..20] == [255; 4])
}

/// The room's interface, minus this computer's limited broadcasts that [keep]
/// refuses. With a VPN as the default route, every app's 255.255.255.255
/// goes to the room's interface (`platform::route_broadcasts`); only the
/// named bottles' go on to the room.
pub struct Guarded<I> {
    pub inner: I,
    pub ports: Arc<RwLock<HashSet<u16>>>,
    /// This player's room address, once the room gives it.
    pub address: Arc<Mutex<Option<Ipv4Addr>>>,
}

impl<I: Iface> Iface for Guarded<I> {
    async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
        loop {
            let n = self.inner.recv(buf).await?;
            let frame = &buf[..n];
            let address = *self.address.lock().unwrap();
            if !limited(frame)
                || address.is_some_and(|a| keep(frame, a, &self.ports.read().unwrap()))
            {
                return Ok(n);
            }
        }
    }

    async fn send(&self, frame: &[u8]) -> io::Result<()> {
        self.inner.send(frame).await
    }
}

/// [frame] as a broadcast from [mac] and [address] on the room, with its
/// checksums recomputed.
pub fn rewrite(frame: &[u8], mac: [u8; 6], address: Ipv4Addr) -> Option<Vec<u8>> {
    let (ip, ihl) = ipv4(frame)?;
    let mut out = Vec::with_capacity(ETHERNET + ip.len());
    out.extend_from_slice(&[0xff; 6]);
    out.extend_from_slice(&mac);
    out.extend_from_slice(&[0x08, 0x00]);
    out.extend_from_slice(ip);
    let ip = &mut out[ETHERNET..];
    ip[12..16].copy_from_slice(&address.octets());
    fix_checksums(ip, ihl);
    Some(out)
}

/// Recomputes the IPv4 header's and the UDP datagram's checksums of [ip],
/// a whole UDP packet with a header of [ihl] bytes, after an address changed.
pub fn fix_checksums(ip: &mut [u8], ihl: usize) {
    ip[10..12].copy_from_slice(&[0, 0]);
    let sum = checksum(&[&ip[..ihl]]);
    ip[10..12].copy_from_slice(&sum.to_be_bytes());
    // A zero UDP checksum means none; otherwise it covers the addresses.
    if ip[ihl + 6..ihl + 8] != [0, 0] {
        ip[ihl + 6..ihl + 8].copy_from_slice(&[0, 0]);
        let udp_len = (ip.len() - ihl) as u16;
        let pseudo = [&ip[12..20], &[0, 17], &udp_len.to_be_bytes()[..]].concat();
        let sum = match checksum(&[&pseudo, &ip[ihl..]]) {
            0 => 0xffff,
            sum => sum,
        };
        ip[ihl + 6..ihl + 8].copy_from_slice(&sum.to_be_bytes());
    }
}

/// The IPv4 packet in an Ethernet frame, trimmed to its total length, with
/// its header length.
pub fn ipv4(frame: &[u8]) -> Option<(&[u8], usize)> {
    if frame.len() < ETHERNET + 20 || frame[12..14] != [0x08, 0x00] {
        return None;
    }
    let ip = &frame[ETHERNET..];
    let ihl = usize::from(ip[0] & 0x0f) * 4;
    let total = usize::from(u16::from_be_bytes([ip[2], ip[3]]));
    if ip[0] >> 4 != 4 || ihl < 20 || total < ihl + 8 || total > ip.len() {
        return None;
    }
    Some((&ip[..total], ihl))
}

/// The Internet checksum of [parts], one after the other.
fn checksum(parts: &[&[u8]]) -> u16 {
    let bytes: Vec<u8> = parts.concat();
    let mut sum: u32 = bytes
        .chunks(2)
        .map(|pair| u32::from(u16::from_be_bytes([pair[0], *pair.get(1).unwrap_or(&0)])))
        .sum();
    while sum > 0xffff {
        sum = (sum & 0xffff) + (sum >> 16);
    }
    !(sum as u16)
}

/// A capture socket on the default interface, opened as root.
#[cfg(unix)]
pub struct Capture {
    fd: std::os::fd::OwnedFd,
    /// This computer's address on that interface.
    pub own: Ipv4Addr,
}

#[cfg(unix)]
impl Capture {
    /// Calls [each] with every frame the filter lets through, until the
    /// socket fails.
    pub fn run(self, mut each: impl FnMut(&[u8])) {
        sys::read_frames(&self.fd, &mut each);
    }
}

/// Opens the capture on the default route's interface.
#[cfg(unix)]
pub fn open() -> std::io::Result<Capture> {
    let iface = crate::platform::default_interface()
        .ok_or_else(|| std::io::Error::other("no default interface"))?;
    let own = crate::subnet::address_of(&iface)
        .ok_or_else(|| std::io::Error::other("no address on the default interface"))?;
    Ok(Capture {
        fd: sys::open(&iface)?,
        own,
    })
}

#[cfg(target_os = "macos")]
mod sys {
    use std::{
        ffi::CString,
        io,
        os::fd::{AsRawFd, FromRawFd, OwnedFd},
    };

    // net/bpf.h: _IOW/_IOWR('B', n, …).
    const BIOCSBLEN: libc::c_ulong = 0xc004_4266;
    const BIOCSETIF: libc::c_ulong = 0x8020_426c;
    const BIOCIMMEDIATE: libc::c_ulong = 0x8004_4270;
    const BIOCSSEESENT: libc::c_ulong = 0x8004_4277;
    const BUFFER: u32 = 1 << 16;

    #[repr(C)]
    struct Insn {
        code: u16,
        jt: u8,
        jf: u8,
        k: u32,
    }

    #[repr(C)]
    struct Program {
        len: libc::c_uint,
        insns: *const Insn,
    }

    fn check(result: libc::c_int) -> io::Result<()> {
        if result < 0 {
            Err(io::Error::last_os_error())
        } else {
            Ok(())
        }
    }

    pub fn open(iface: &str) -> io::Result<OwnedFd> {
        let fd = (0..256)
            .find_map(|n| {
                let path = CString::new(format!("/dev/bpf{n}")).unwrap();
                // SAFETY: a plain open of a NUL-terminated path.
                let fd = unsafe { libc::open(path.as_ptr(), libc::O_RDONLY) };
                (fd >= 0).then(|| unsafe { OwnedFd::from_raw_fd(fd) })
            })
            .ok_or_else(io::Error::last_os_error)?;
        let raw = fd.as_raw_fd();
        let insns: Vec<Insn> = super::FILTER
            .iter()
            .map(|&(code, jt, jf, k)| Insn { code, jt, jf, k })
            .collect();
        let program = Program {
            len: insns.len() as libc::c_uint,
            insns: insns.as_ptr(),
        };
        let mut ifreq = [0u8; 32];
        let name = iface.as_bytes();
        if name.len() >= 16 {
            return Err(io::Error::other("interface name too long"));
        }
        ifreq[..name.len()].copy_from_slice(name);
        let (mut size, on) = (BUFFER, 1u32);
        // SAFETY: each ioctl gets the argument type net/bpf.h declares.
        unsafe {
            check(libc::ioctl(raw, BIOCSBLEN, &mut size))?;
            check(libc::ioctl(raw, BIOCSETIF, ifreq.as_ptr()))?;
            check(libc::ioctl(raw, BIOCIMMEDIATE, &on))?;
            check(libc::ioctl(raw, BIOCSSEESENT, &on))?;
            check(libc::ioctl(raw, libc::BIOCSETF, &program))?;
        }
        Ok(fd)
    }

    pub fn read_frames(fd: &OwnedFd, each: &mut impl FnMut(&[u8])) {
        let mut buf = vec![0u8; BUFFER as usize];
        let header = std::mem::size_of::<libc::bpf_hdr>();
        loop {
            // SAFETY: reads into a buffer of the size BIOCSBLEN set.
            let n = unsafe { libc::read(fd.as_raw_fd(), buf.as_mut_ptr().cast(), buf.len()) };
            if n <= 0 {
                return;
            }
            let n = n as usize;
            let mut at = 0;
            while at + header <= n {
                // SAFETY: a bpf_hdr starts at every word-aligned record.
                let hdr: libc::bpf_hdr =
                    unsafe { std::ptr::read_unaligned(buf[at..].as_ptr().cast()) };
                let start = at + usize::from(hdr.bh_hdrlen);
                let end = start + hdr.bh_caplen as usize;
                if end > n {
                    break;
                }
                each(&buf[start..end]);
                at = (end + 3) & !3;
            }
        }
    }
}

#[cfg(target_os = "linux")]
mod sys {
    use std::{
        ffi::CString,
        io,
        os::fd::{AsRawFd, FromRawFd, OwnedFd},
    };

    const SO_ATTACH_FILTER: libc::c_int = 26;
    const PACKET_OUTGOING: u8 = 4;

    fn check(result: libc::c_int) -> io::Result<()> {
        if result < 0 {
            Err(io::Error::last_os_error())
        } else {
            Ok(())
        }
    }

    pub fn open(iface: &str) -> io::Result<OwnedFd> {
        let protocol = (libc::ETH_P_IP as u16).to_be();
        // SAFETY: socket, bind and setsockopt get the types packet(7) names.
        unsafe {
            let raw = libc::socket(libc::AF_PACKET, libc::SOCK_RAW, libc::c_int::from(protocol));
            check(raw)?;
            let fd = OwnedFd::from_raw_fd(raw);
            let name = CString::new(iface).map_err(io::Error::other)?;
            let index = libc::if_nametoindex(name.as_ptr());
            if index == 0 {
                return Err(io::Error::last_os_error());
            }
            let mut addr: libc::sockaddr_ll = std::mem::zeroed();
            addr.sll_family = libc::AF_PACKET as u16;
            addr.sll_protocol = protocol;
            addr.sll_ifindex = index as i32;
            check(libc::bind(
                raw,
                (&addr as *const libc::sockaddr_ll).cast(),
                std::mem::size_of::<libc::sockaddr_ll>() as u32,
            ))?;
            let insns: Vec<libc::sock_filter> = super::FILTER
                .iter()
                .map(|&(code, jt, jf, k)| libc::sock_filter { code, jt, jf, k })
                .collect();
            let program = libc::sock_fprog {
                len: insns.len() as u16,
                filter: insns.as_ptr() as *mut _,
            };
            check(libc::setsockopt(
                raw,
                libc::SOL_SOCKET,
                SO_ATTACH_FILTER,
                (&program as *const libc::sock_fprog).cast(),
                std::mem::size_of::<libc::sock_fprog>() as u32,
            ))?;
            Ok(fd)
        }
    }

    pub fn read_frames(fd: &OwnedFd, each: &mut impl FnMut(&[u8])) {
        let mut buf = vec![0u8; 65536];
        loop {
            // SAFETY: recvfrom fills [buf] and [from], both sized here.
            let mut from: libc::sockaddr_ll = unsafe { std::mem::zeroed() };
            let mut len = std::mem::size_of::<libc::sockaddr_ll>() as u32;
            let n = unsafe {
                libc::recvfrom(
                    fd.as_raw_fd(),
                    buf.as_mut_ptr().cast(),
                    buf.len(),
                    0,
                    (&mut from as *mut libc::sockaddr_ll).cast(),
                    &mut len,
                )
            };
            if n <= 0 {
                return;
            }
            // Only what this computer sends, not what others broadcast to it.
            if from.sll_pkttype == PACKET_OUTGOING {
                each(&buf[..n as usize]);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const OWN: Ipv4Addr = Ipv4Addr::new(192, 168, 8, 212);
    const ROOM: Ipv4Addr = Ipv4Addr::new(10, 78, 42, 2);
    const MAC: [u8; 6] = [2, 0, 0, 0, 0, 0xa];

    /// A broadcast from [src]:[sport] to 47624, with a UDP checksum.
    fn broadcast(src: Ipv4Addr, sport: u16) -> Vec<u8> {
        let payload = b"bodega-lan-probe";
        let udp_len = 8 + payload.len() as u16;
        let mut ip = vec![0x45, 0, 0, 0, 0x12, 0x34, 0, 0, 64, 17, 0, 0];
        ip.extend_from_slice(&src.octets());
        ip.extend_from_slice(&[255; 4]);
        ip[2..4].copy_from_slice(&(20 + udp_len).to_be_bytes());
        let sum = checksum(&[&ip]);
        ip[10..12].copy_from_slice(&sum.to_be_bytes());
        let mut udp = [
            &sport.to_be_bytes()[..],
            &47624u16.to_be_bytes(),
            &udp_len.to_be_bytes(),
            &[0, 0],
        ]
        .concat();
        udp.extend_from_slice(payload);
        let pseudo = [&ip[12..20], &[0, 17], &udp_len.to_be_bytes()[..]].concat();
        let sum = checksum(&[&pseudo, &udp]);
        udp[6..8].copy_from_slice(&sum.to_be_bytes());
        // Ethernet padding past the IP packet must be ignored.
        [
            &[0xff; 6][..],
            &[0xa4, 0x83, 0xe7, 1, 2, 3],
            &[0x08, 0x00],
            &ip,
            &udp,
            &[0; 6],
        ]
        .concat()
    }

    fn ports() -> HashSet<u16> {
        HashSet::from([6112])
    }

    #[test]
    fn only_255_255_255_255_is_a_limited_broadcast() {
        assert!(limited(&broadcast(ROOM, 6112)));
        let mut subnet = broadcast(ROOM, 6112);
        subnet[14 + 16..14 + 20].copy_from_slice(&[10, 78, 42, 255]);
        assert!(!limited(&subnet));
        assert!(!limited(&[0; 20]));
    }

    // LN7: with a VPN, every app's limited broadcasts reach the room's
    // interface; only the named bottles' go on to the room.
    #[tokio::test]
    async fn the_room_gets_only_the_named_bottles_limited_broadcasts() {
        let (inner, host) = crate::iface::mem();
        let address = Arc::new(Mutex::new(None));
        let guarded = Guarded {
            inner,
            ports: Arc::new(RwLock::new(ports())),
            address: address.clone(),
        };
        let mut subnet = broadcast(ROOM, 5353);
        subnet[14 + 16..14 + 20].copy_from_slice(&[10, 78, 42, 255]);
        // Before the room gives an address, none; then the named port's only.
        for frame in [
            broadcast(ROOM, 6112),
            subnet.clone(),
            broadcast(ROOM, 17500),
            broadcast(ROOM, 6112),
        ] {
            host.send.send(frame).unwrap();
        }
        let mut buf = [0; 1500];
        let n = guarded.recv(&mut buf).await.unwrap();
        assert_eq!(buf[..n], subnet[..]);
        *address.lock().unwrap() = Some(ROOM);
        let n = guarded.recv(&mut buf).await.unwrap();
        assert_eq!(buf[..n], broadcast(ROOM, 6112)[..]);
    }

    #[test]
    fn keeps_only_this_computers_broadcasts_from_the_named_ports() {
        assert!(keep(&broadcast(OWN, 6112), OWN, &ports()));
        assert!(!keep(&broadcast(OWN, 5353), OWN, &ports()));
        assert!(!keep(
            &broadcast(Ipv4Addr::new(192, 168, 8, 9), 6112),
            OWN,
            &ports()
        ));
        let mut tcp = broadcast(OWN, 6112);
        tcp[14 + 9] = 6;
        assert!(!keep(&tcp, OWN, &ports()));
        let mut fragment = broadcast(OWN, 6112);
        fragment[14 + 6] = 0x20;
        assert!(!keep(&fragment, OWN, &ports()));
        assert!(!keep(&broadcast(OWN, 6112)[..30], OWN, &ports()));
    }

    #[test]
    fn rewrites_the_source_and_both_checksums() {
        let out = rewrite(&broadcast(OWN, 6112), MAC, ROOM).unwrap();
        assert_eq!(out[0..6], [0xff; 6]);
        assert_eq!(out[6..12], MAC);
        let ip = &out[14..];
        assert_eq!(ip.len(), 20 + 8 + 16, "the padding is gone");
        assert_eq!(ip[12..16], ROOM.octets());
        assert_eq!(checksum(&[&ip[..20]]), 0, "the IP checksum checks");
        let udp_len = (ip.len() - 20) as u16;
        let pseudo = [&ip[12..20], &[0, 17], &udp_len.to_be_bytes()[..]].concat();
        assert_eq!(
            checksum(&[&pseudo, &ip[20..]]),
            0,
            "the UDP checksum checks"
        );
        assert_eq!(&ip[28..], b"bodega-lan-probe");
    }

    #[test]
    fn a_zero_udp_checksum_stays_zero() {
        let mut frame = broadcast(OWN, 6112);
        frame[14 + 20 + 6..14 + 20 + 8].copy_from_slice(&[0, 0]);
        let out = rewrite(&frame, MAC, ROOM).unwrap();
        assert_eq!(out[14 + 26..14 + 28], [0, 0]);
    }
}
