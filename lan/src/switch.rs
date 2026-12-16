//! The room's switch, on its creator (LN5): learns which port each MAC
//! address is behind, floods broadcasts and unknown destinations, and never
//! sends a frame back where it came from.

use std::collections::HashMap;

/// Where a frame comes from or goes to.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Port {
    /// The creator's own interface.
    Local,
    /// A member, by its connection's id.
    Member(usize),
}

#[derive(Default)]
pub struct Switch {
    table: HashMap<[u8; 6], Port>,
}

impl Switch {
    /// The ports [frame] goes to, among [ports], having learned its source.
    pub fn route(&mut self, from: Port, frame: &[u8], ports: &[Port]) -> Vec<Port> {
        if frame.len() < 14 {
            return vec![];
        }
        let dst: [u8; 6] = frame[0..6].try_into().unwrap();
        let src: [u8; 6] = frame[6..12].try_into().unwrap();
        if src[0] & 1 == 0 {
            self.table.insert(src, from);
        }
        let flood = || ports.iter().copied().filter(|p| *p != from).collect();
        if dst[0] & 1 == 1 {
            return flood();
        }
        match self.table.get(&dst) {
            Some(port) if *port == from => vec![],
            Some(port) if ports.contains(port) => vec![*port],
            _ => flood(),
        }
    }

    /// Forgets the addresses learned behind [port].
    pub fn forget(&mut self, port: Port) {
        self.table.retain(|_, p| *p != port);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn frame(dst: [u8; 6], src: [u8; 6]) -> Vec<u8> {
        [&dst[..], &src[..], &[0x08, 0x00], &[0; 20]].concat()
    }

    const A: [u8; 6] = [2, 0, 0, 0, 0, 0xa];
    const B: [u8; 6] = [2, 0, 0, 0, 0, 0xb];
    const ALL: [u8; 6] = [0xff; 6];
    const PORTS: [Port; 3] = [Port::Local, Port::Member(1), Port::Member(2)];

    #[test]
    fn broadcast_goes_to_all_but_the_sender() {
        let mut s = Switch::default();
        assert_eq!(
            s.route(Port::Member(1), &frame(ALL, A), &PORTS),
            [Port::Local, Port::Member(2)]
        );
    }

    #[test]
    fn unicast_goes_where_its_address_was_learned() {
        let mut s = Switch::default();
        // Unknown yet: flooded.
        assert_eq!(
            s.route(Port::Member(1), &frame(B, A), &PORTS),
            [Port::Local, Port::Member(2)]
        );
        s.route(Port::Member(2), &frame(ALL, B), &PORTS);
        assert_eq!(
            s.route(Port::Member(1), &frame(B, A), &PORTS),
            [Port::Member(2)]
        );
        // Back to where it came from: nowhere.
        assert_eq!(
            s.route(Port::Member(2), &frame(B, [2, 0, 0, 0, 0, 0xc]), &PORTS),
            []
        );
    }

    #[test]
    fn a_member_that_left_is_forgotten_and_short_frames_go_nowhere() {
        let mut s = Switch::default();
        s.route(Port::Member(2), &frame(ALL, B), &PORTS);
        s.forget(Port::Member(2));
        assert_eq!(
            s.route(Port::Member(1), &frame(B, A), &PORTS[..2]),
            [Port::Local]
        );
        assert_eq!(s.route(Port::Local, &[0; 13], &PORTS), []);
    }
}
