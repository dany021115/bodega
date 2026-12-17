//! The room's subnet, `10.78.N.0/24` (LN3).

use std::net::Ipv4Addr;

pub const PREFIX: u8 = 24;

/// The room's address for host number [host] (1 for the creator).
pub fn address(subnet: u8, host: u8) -> Ipv4Addr {
    Ipv4Addr::new(10, 78, subnet, host)
}

/// This computer's IPv4 addresses with their netmasks.
pub fn local_networks() -> Vec<(Ipv4Addr, Ipv4Addr)> {
    local_interfaces()
        .into_iter()
        .map(|(_, a, m, _)| (a, m))
        .collect()
}

/// This computer's IPv4 addresses: interface, address, netmask, and whether
/// the interface takes broadcasts.
pub fn local_interfaces() -> Vec<(String, Ipv4Addr, Ipv4Addr, bool)> {
    let mut out = vec![];
    let mut list: *mut libc::ifaddrs = std::ptr::null_mut();
    // SAFETY: getifaddrs fills [list], which freeifaddrs releases; every
    // pointer is checked before it is read.
    unsafe {
        if libc::getifaddrs(&mut list) != 0 {
            return out;
        }
        let mut item = list;
        while !item.is_null() {
            let ifa = &*item;
            if !ifa.ifa_addr.is_null()
                && !ifa.ifa_netmask.is_null()
                && i32::from((*ifa.ifa_addr).sa_family) == libc::AF_INET
            {
                let addr = &*(ifa.ifa_addr as *const libc::sockaddr_in);
                let mask = &*(ifa.ifa_netmask as *const libc::sockaddr_in);
                let name = std::ffi::CStr::from_ptr(ifa.ifa_name)
                    .to_string_lossy()
                    .into_owned();
                out.push((
                    name,
                    Ipv4Addr::from(u32::from_be(addr.sin_addr.s_addr)),
                    Ipv4Addr::from(u32::from_be(mask.sin_addr.s_addr)),
                    ifa.ifa_flags & libc::IFF_BROADCAST as libc::c_uint != 0,
                ));
            }
            item = ifa.ifa_next;
        }
        libc::freeifaddrs(list);
    }
    out
}

/// The IPv4 address of the interface named [name].
pub fn address_of(name: &str) -> Option<Ipv4Addr> {
    local_interfaces()
        .into_iter()
        .find(|(n, ..)| n == name)
        .map(|(_, a, ..)| a)
}

/// Whether the interface named [name] takes broadcasts: a VPN's tunnel
/// doesn't.
pub fn broadcasts(name: &str) -> bool {
    local_interfaces()
        .iter()
        .any(|(n, _, _, broadcast)| n == name && *broadcast)
}

/// Whether `10.78.[subnet].0/24` overlaps one of [networks].
pub fn overlaps(subnet: u8, networks: &[(Ipv4Addr, Ipv4Addr)]) -> bool {
    let room = u32::from(address(subnet, 0));
    networks.iter().any(|(addr, mask)| {
        let mask = u32::from(*mask) & 0xffff_ff00;
        u32::from(*addr) & mask == room & mask
    })
}

/// A subnet that overlaps none of [networks]: a random one when it can.
pub fn choose(networks: &[(Ipv4Addr, Ipv4Addr)], mut random: impl FnMut() -> u8) -> Option<u8> {
    (0..64)
        .map(|_| random())
        .chain(0..=255)
        .find(|n| !overlaps(*n, networks))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn net(a: [u8; 4], prefix: u32) -> (Ipv4Addr, Ipv4Addr) {
        (Ipv4Addr::from(a), Ipv4Addr::from(u32::MAX << (32 - prefix)))
    }

    #[test]
    fn overlap_on_the_shorter_mask() {
        assert!(overlaps(5, &[net([10, 78, 5, 9], 24)]));
        assert!(overlaps(5, &[net([10, 1, 2, 3], 8)]));
        assert!(overlaps(5, &[net([10, 78, 5, 129], 25)]));
        assert!(!overlaps(
            5,
            &[net([10, 78, 6, 1], 24), net([192, 168, 8, 212], 24)]
        ));
        assert!(!overlaps(5, &[net([127, 0, 0, 1], 8)]));
    }

    #[test]
    fn choose_skips_what_overlaps() {
        let taken = [net([10, 78, 7, 1], 24)];
        let mut picks = [7, 7, 9].into_iter();
        assert_eq!(choose(&taken, || picks.next().unwrap_or(7)), Some(9));
        assert_eq!(choose(&[net([10, 0, 0, 1], 8)], || 1), None);
        assert_eq!(choose(&[], || 42), Some(42));
    }

    #[test]
    fn this_computer_has_networks() {
        assert!(local_networks().iter().any(|(a, _)| a.is_loopback()));
    }
}
