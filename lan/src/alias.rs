//! The addresses a game names (LN13). A game may tell the others to reach its
//! host at that computer's own addresses (its Wi-Fi's, a VPN's), which they
//! can't reach, instead of its room address. Each player announces its
//! private addresses; the others route them into the room, and [Aliased]
//! swaps each for that player's room address, out and back, for the bottles'
//! UDP only.

use std::{
    collections::{HashMap, HashSet},
    io,
    net::Ipv4Addr,
    sync::{Arc, Mutex, RwLock},
};

use crate::{capture, cmd::Player, iface::Iface, subnet};

/// Most addresses a player announces.
pub const MAX_ALIASES: usize = 8;
/// Most host routes the parent adds for one room.
pub const MAX_ROUTES: usize = 64;
const MAX_FLOWS: usize = 4096;
const ETHERNET: usize = 14;

/// Whether [a] is private (10/8, 172.16/12, 192.168/16, or 100.64/10, which
/// VPNs use) and outside the rooms' 10.78/16.
pub fn private(a: Ipv4Addr) -> bool {
    let [x, y, ..] = a.octets();
    (a.is_private() || (x == 100 && (64..128).contains(&y))) && [x, y] != [10, 78]
}

/// [aliases] kept private, each once, at most [MAX_ALIASES].
pub fn clean(aliases: &[Ipv4Addr]) -> Vec<Ipv4Addr> {
    let mut out: Vec<Ipv4Addr> = vec![];
    for a in aliases.iter().copied().filter(|a| private(*a)) {
        if !out.contains(&a) && out.len() < MAX_ALIASES {
            out.push(a);
        }
    }
    out
}

/// What this computer announces: its private addresses but the room
/// interface [room]'s.
pub fn own(room: &str) -> Vec<Ipv4Addr> {
    let addresses: Vec<Ipv4Addr> = subnet::local_interfaces()
        .into_iter()
        .filter(|(name, ..)| name != room)
        .map(|(_, a, ..)| a)
        .collect();
    clean(&addresses)
}

/// The other players' aliases, each to its player's room address: not
/// this player's ([me]), not one of [mine], and not one two players name.
pub fn routes(players: &[Player], me: Ipv4Addr, mine: &[Ipv4Addr]) -> HashMap<Ipv4Addr, Ipv4Addr> {
    let mut seen: HashMap<Ipv4Addr, Option<Ipv4Addr>> = HashMap::new();
    for player in players {
        let Ok(room) = player.address.parse::<Ipv4Addr>() else {
            continue;
        };
        if room == me {
            continue;
        }
        for a in clean(&player.aliases) {
            if mine.contains(&a) {
                continue;
            }
            seen.entry(a)
                .and_modify(|r| {
                    if *r != Some(room) {
                        *r = None;
                    }
                })
                .or_insert(Some(room));
        }
    }
    seen.into_iter()
        .filter_map(|(a, room)| room.map(|r| (a, r)))
        .collect()
}

/// The aliases routed now, and the UDP flows sent to them.
#[derive(Default)]
pub struct Table {
    routes: HashMap<Ipv4Addr, Ipv4Addr>,
    /// (this computer's port, the player's port, its room address) → alias.
    flows: HashMap<(u16, u16, Ipv4Addr), Ipv4Addr>,
}

/// The whole UDP packet in [frame], its header length, and whether it is
/// one: not a fragment.
fn udp(frame: &[u8]) -> Option<(usize, usize)> {
    let (ip, ihl) = capture::ipv4(frame)?;
    let fragment = u16::from_be_bytes([ip[6], ip[7]]) & 0x3fff != 0;
    (ip[9] == 17 && !fragment).then_some((ip.len(), ihl))
}

fn port(ip: &[u8], at: usize) -> u16 {
    u16::from_be_bytes([ip[at], ip[at + 1]])
}

fn address(bytes: &[u8]) -> Ipv4Addr {
    Ipv4Addr::new(bytes[0], bytes[1], bytes[2], bytes[3])
}

impl Table {
    pub fn set(&mut self, routes: HashMap<Ipv4Addr, Ipv4Addr>) {
        self.flows.retain(|_, a| routes.contains_key(a));
        self.routes = routes;
    }

    /// A frame from this computer into the room: to an alias, only a
    /// bottle's UDP goes on, to that player's room address; with no [ports]
    /// (Windows, which has no bottles), any program's UDP. False drops it.
    pub fn outbound(&mut self, frame: &mut [u8], ports: Option<&HashSet<u16>>) -> bool {
        let Some((ip, _)) = capture::ipv4(frame) else {
            return true;
        };
        let Some(&room) = self.routes.get(&address(&ip[16..20])) else {
            return true;
        };
        let Some((len, ihl)) = udp(frame) else {
            return false;
        };
        let ip = &mut frame[ETHERNET..ETHERNET + len];
        let (mine, theirs) = (port(ip, ihl), port(ip, ihl + 2));
        if ports.is_some_and(|ports| !ports.contains(&mine)) {
            return false;
        }
        if self.flows.len() >= MAX_FLOWS {
            // ponytail: forgets every flow at once; an LRU if a game minds.
            self.flows.clear();
        }
        self.flows
            .insert((mine, theirs, room), address(&ip[16..20]));
        ip[16..20].copy_from_slice(&room.octets());
        capture::fix_checksums(ip, ihl);
        true
    }

    /// A frame from the room to this computer: the replies on a flow sent to
    /// an alias come back from it.
    pub fn inbound(&self, frame: &mut [u8]) {
        let Some((len, ihl)) = udp(frame) else {
            return;
        };
        let ip = &mut frame[ETHERNET..ETHERNET + len];
        let key = (port(ip, ihl + 2), port(ip, ihl), address(&ip[12..16]));
        if let Some(alias) = self.flows.get(&key) {
            ip[12..16].copy_from_slice(&alias.octets());
            capture::fix_checksums(ip, ihl);
        }
    }
}

/// The room's interface with the other players' aliases swapped (LN13).
pub struct Aliased<I> {
    pub inner: I,
    pub table: Arc<Mutex<Table>>,
    /// The bottles' UDP ports, as for the broadcasts (LN7); none on Windows
    /// (windows-rooms WR6).
    pub ports: Option<Arc<RwLock<HashSet<u16>>>>,
}

impl<I: Iface> Iface for Aliased<I> {
    async fn recv(&self, buf: &mut [u8]) -> io::Result<usize> {
        loop {
            let n = self.inner.recv(buf).await?;
            let ports = self.ports.as_ref().map(|p| p.read().unwrap());
            if self
                .table
                .lock()
                .unwrap()
                .outbound(&mut buf[..n], ports.as_deref())
            {
                return Ok(n);
            }
        }
    }

    async fn send(&self, frame: &[u8]) -> io::Result<()> {
        let mut frame = frame.to_vec();
        self.table.lock().unwrap().inbound(&mut frame);
        self.inner.send(&frame).await
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const ME: Ipv4Addr = Ipv4Addr::new(10, 78, 42, 1);
    const ANA: Ipv4Addr = Ipv4Addr::new(10, 78, 42, 2);
    const WIFI: Ipv4Addr = Ipv4Addr::new(192, 168, 1, 101);
    const VPN: Ipv4Addr = Ipv4Addr::new(10, 131, 48, 216);

    /// A UDP frame with right checksums.
    fn frame(src: Ipv4Addr, dst: Ipv4Addr, sport: u16, dport: u16) -> Vec<u8> {
        let payload = b"blur";
        let len = 28 + payload.len() as u16;
        let mut ip = vec![0x45, 0, 0, 0, 0, 0, 0, 0, 64, 17, 0, 0];
        ip[2..4].copy_from_slice(&len.to_be_bytes());
        ip.extend_from_slice(&src.octets());
        ip.extend_from_slice(&dst.octets());
        ip.extend_from_slice(&sport.to_be_bytes());
        ip.extend_from_slice(&dport.to_be_bytes());
        ip.extend_from_slice(&(len - 20).to_be_bytes());
        ip.extend_from_slice(&[0xab, 0xcd]); // computed below
        ip.extend_from_slice(payload);
        capture::fix_checksums(&mut ip, 20);
        [&[2; 6][..], &[4; 6], &[0x08, 0x00], &ip].concat()
    }

    fn player(address: Ipv4Addr, aliases: &[Ipv4Addr]) -> Player {
        Player {
            name: "p".into(),
            address: address.to_string(),
            path: "relay".into(),
            aliases: aliases.to_vec(),
        }
    }

    #[test]
    fn only_private_addresses_outside_the_rooms_are_aliases() {
        for a in [
            "10.1.2.3",
            "172.16.0.1",
            "192.168.1.1",
            "100.64.0.1",
            "100.127.9.9",
        ] {
            assert!(private(a.parse().unwrap()), "{a}");
        }
        for a in [
            "172.32.0.1",
            "100.128.0.1",
            "8.8.8.8",
            "10.78.1.2",
            "127.0.0.1",
        ] {
            assert!(!private(a.parse().unwrap()), "{a}");
        }
        let many: Vec<Ipv4Addr> = (1..=20).map(|n| Ipv4Addr::new(10, 0, 0, n)).collect();
        assert_eq!(clean(&many).len(), MAX_ALIASES);
        assert_eq!(clean(&[WIFI, WIFI, "8.8.8.8".parse().unwrap()]), [WIFI]);
    }

    #[test]
    fn routes_skip_this_player_its_own_and_the_ambiguous() {
        let beto = Ipv4Addr::new(10, 78, 42, 3);
        let shared = Ipv4Addr::new(10, 2, 0, 2); // ProtonVPN gives everyone this
        let mine = Ipv4Addr::new(192, 168, 8, 212);
        let players = [
            player(ME, &[mine]),
            player(ANA, &[WIFI, VPN, shared, mine]),
            player(beto, &[shared]),
        ];
        let routes = routes(&players, ME, &[mine]);
        assert_eq!(routes, HashMap::from([(WIFI, ANA), (VPN, ANA)]));
    }

    #[test]
    fn a_bottles_udp_to_an_alias_goes_to_the_player_and_back() {
        let mut table = Table::default();
        table.set(HashMap::from([(VPN, ANA)]));
        let ports = HashSet::from([3074]);

        let mut out = frame(ME, VPN, 3074, 3074);
        assert!(table.outbound(&mut out, Some(&ports)));
        assert_eq!(out, frame(ME, ANA, 3074, 3074));

        let mut back = frame(ANA, ME, 3074, 3074);
        table.inbound(&mut back);
        assert_eq!(back, frame(VPN, ME, 3074, 3074));

        // Another flow from the same player stays as it is.
        let mut other = frame(ANA, ME, 50001, 50001);
        table.inbound(&mut other);
        assert_eq!(other, frame(ANA, ME, 50001, 50001));
    }

    #[test]
    fn only_the_bottles_reach_an_alias_and_the_rest_passes() {
        let mut table = Table::default();
        table.set(HashMap::from([(VPN, ANA)]));
        let ports = HashSet::from([3074]);
        // Another program's datagram to the alias (a DNS query, say) is dropped.
        assert!(!table.outbound(&mut frame(ME, VPN, 53000, 53), Some(&ports)));
        // Room traffic is untouched.
        let mut room = frame(ME, ANA, 53000, 53);
        assert!(table.outbound(&mut room, Some(&ports)));
        assert_eq!(room, frame(ME, ANA, 53000, 53));
        // A player who left: its flows go with its routes.
        assert!(table.outbound(&mut frame(ME, VPN, 3074, 3074), Some(&ports)));
        table.set(HashMap::new());
        let mut back = frame(ANA, ME, 3074, 3074);
        table.inbound(&mut back);
        assert_eq!(back, frame(ANA, ME, 3074, 3074));
    }

    #[test]
    fn with_no_bottles_any_udp_reaches_an_alias_but_not_tcp() {
        let mut table = Table::default();
        table.set(HashMap::from([(VPN, ANA)]));
        let mut out = frame(ME, VPN, 53000, 6112);
        assert!(table.outbound(&mut out, None));
        assert_eq!(out, frame(ME, ANA, 53000, 6112));
        let mut back = frame(ANA, ME, 6112, 53000);
        table.inbound(&mut back);
        assert_eq!(back, frame(VPN, ME, 6112, 53000));
        let mut tcp = frame(ME, VPN, 53000, 6112);
        tcp[14 + 9] = 6;
        assert!(!table.outbound(&mut tcp, None));
    }
}
