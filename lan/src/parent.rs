//! What the privileged side takes from the room's side, and its checks (LN2,
//! LN13): the Unix parent's and the Windows service's (windows-rooms WR3).

use std::{collections::HashSet, net::Ipv4Addr};

use serde::{Deserialize, Serialize};

use crate::{alias, subnet};

/// What the room's side says once it knows the room's address.
#[derive(Serialize, Deserialize)]
pub struct Config {
    pub address: Ipv4Addr,
    pub prefix: u8,
    pub mtu: u16,
}

/// What it asks after that (LN13): route [alias] through the player at
/// [via], or, with none, no longer.
#[derive(Serialize, Deserialize)]
pub struct Route {
    pub alias: Ipv4Addr,
    pub via: Option<Ipv4Addr>,
}

/// The system's side of an alias route.
pub trait Routes {
    /// Routes [alias] to the room's player at [via]; [again] when it routes
    /// it already.
    fn route_alias(&self, alias: Ipv4Addr, via: Ipv4Addr, again: bool);
    fn unroute_alias(&self, alias: Ipv4Addr);
    /// Whether this computer reaches [alias] only by a default route: its
    /// own, or a VPN's halves.
    fn routed_by_default(&self, alias: Ipv4Addr) -> bool;
    /// Whether [alias] is one of this computer's addresses.
    fn is_local(&self, alias: Ipv4Addr) -> bool {
        subnet::local_networks().iter().any(|(a, _)| *a == alias)
    }
}

/// The room's side's one config line, only if it is a room address.
pub fn parse_config(line: &str) -> Result<Config, String> {
    let config: Config = serde_json::from_str(line).map_err(|_| "config".to_string())?;
    let [a, b, _, host] = config.address.octets();
    let room = [a, b] == [10, 78] && (1..255).contains(&host);
    if !room || config.prefix != subnet::PREFIX || !(576..=1500).contains(&config.mtu) {
        return Err("config".into());
    }
    Ok(config)
}

/// Whether [alias] may be routed through [via] for the player at [own]
/// (LN13): a private alias, through another address in [own]'s room.
pub fn allowed(alias: Ipv4Addr, via: Ipv4Addr, own: Ipv4Addr) -> bool {
    let ([a, b, c, host], [x, y, z, _]) = (via.octets(), own.octets());
    alias::private(alias) && [a, b, c] == [x, y, z] && (1..255).contains(&host) && via != own
}

/// Applies [line] if it is a route that may be added (LN13): [allowed], not
/// one of this computer's addresses, and one it otherwise reaches only by a
/// default route, so never its own networks, its router or a route more
/// specific than a VPN's; at most [alias::MAX_ROUTES]. Removes only what it
/// added. The system drops them all with the interface.
pub fn apply_route(
    line: &str,
    own: Ipv4Addr,
    routed: &mut HashSet<Ipv4Addr>,
    system: &impl Routes,
) {
    let Ok(Route { alias, via }) = serde_json::from_str(line) else {
        return;
    };
    let Some(via) = via else {
        if routed.remove(&alias) {
            system.unroute_alias(alias);
        }
        return;
    };
    let again = routed.contains(&alias);
    if allowed(alias, via, own)
        && (again
            || routed.len() < alias::MAX_ROUTES
                && !system.is_local(alias)
                && system.routed_by_default(alias))
    {
        system.route_alias(alias, via, again);
        routed.insert(alias);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_private_alias_through_another_player_is_allowed() {
        let own = "10.78.42.1".parse().unwrap();
        let ok =
            |alias: &str, via: &str| allowed(alias.parse().unwrap(), via.parse().unwrap(), own);
        assert!(ok("10.131.48.216", "10.78.42.2"));
        assert!(ok("192.168.1.101", "10.78.42.7"));
        // Public, the rooms' own, or not through another player in this room.
        assert!(!ok("8.8.8.8", "10.78.42.2"));
        assert!(!ok("10.78.9.9", "10.78.42.2"));
        assert!(!ok("10.131.48.216", "10.78.42.1"));
        assert!(!ok("10.131.48.216", "10.78.43.2"));
        assert!(!ok("10.131.48.216", "10.78.42.255"));
        assert!(!ok("10.131.48.216", "192.168.1.1"));
    }

    #[test]
    fn only_a_room_address_is_taken() {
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

    /// A system that routes everything by default, and records what it did.
    #[derive(Default)]
    pub struct Fake {
        pub log: std::sync::Mutex<Vec<String>>,
        pub local: Vec<Ipv4Addr>,
    }

    impl Routes for Fake {
        fn route_alias(&self, alias: Ipv4Addr, via: Ipv4Addr, again: bool) {
            let line = format!(
                "route {alias} via {via}{}",
                if again { " again" } else { "" }
            );
            self.log.lock().unwrap().push(line);
        }
        fn unroute_alias(&self, alias: Ipv4Addr) {
            self.log.lock().unwrap().push(format!("unroute {alias}"));
        }
        fn routed_by_default(&self, alias: Ipv4Addr) -> bool {
            alias != Ipv4Addr::new(192, 168, 8, 1)
        }
        fn is_local(&self, alias: Ipv4Addr) -> bool {
            self.local.contains(&alias)
        }
    }

    #[test]
    fn routes_pass_the_checks_and_go_only_once_added() {
        let own = "10.78.42.1".parse().unwrap();
        let system = Fake {
            local: vec!["192.168.8.20".parse().unwrap()],
            ..Fake::default()
        };
        let mut routed = HashSet::new();
        for line in [
            r#"{"alias":"192.168.1.101","via":"10.78.42.2"}"#,
            r#"{"alias":"192.168.1.101","via":"10.78.42.3"}"#,
            // Its router, its own address, public, garbage, never added.
            r#"{"alias":"192.168.8.1","via":"10.78.42.2"}"#,
            r#"{"alias":"192.168.8.20","via":"10.78.42.2"}"#,
            r#"{"alias":"8.8.8.8","via":"10.78.42.2"}"#,
            r#"{"alias":"10.1.1.1","via":null}"#,
            "route delete default",
            r#"{"alias":"192.168.1.101","via":null}"#,
        ] {
            apply_route(line, own, &mut routed, &system);
        }
        assert_eq!(
            *system.log.lock().unwrap(),
            [
                "route 192.168.1.101 via 10.78.42.2",
                "route 192.168.1.101 via 10.78.42.3 again",
                "unroute 192.168.1.101",
            ]
        );
        assert!(routed.is_empty());
    }
}
