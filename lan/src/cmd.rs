//! The helper's standard input and output: one JSON object per line (LN2).

use serde::{Deserialize, Serialize};

/// Longest line read from standard input.
pub const MAX_LINE: usize = 8192;
/// Longest display name, in characters (LN4).
pub const MAX_NAME: usize = 32;
const MAX_CODE: usize = 4096;
const MAX_RELAY: usize = 512;
const MAX_PORTS: usize = 1024;

/// What Bodega asks the helper to do.
#[derive(Debug, Deserialize, PartialEq)]
#[serde(tag = "cmd", rename_all = "lowercase")]
pub enum Command {
    /// Open a room through [relay].
    Open {
        name: String,
        relay: String,
    },
    /// Join the room of [code].
    Join {
        name: String,
        code: String,
    },
    /// The UDP ports whose limited broadcasts go into the room (LN7).
    Ports {
        udp: Vec<u16>,
    },
    Leave,
}

/// Parses one line, refusing what doesn't fit the limits.
pub fn parse(line: &str) -> Result<Command, String> {
    if line.len() > MAX_LINE {
        return Err("line too long".into());
    }
    let command: Command = serde_json::from_str(line).map_err(|e| e.to_string())?;
    match &command {
        Command::Open { name, relay } => {
            check_name(name)?;
            if relay.len() > MAX_RELAY {
                return Err("relay too long".into());
            }
        }
        Command::Join { name, code } => {
            check_name(name)?;
            if code.len() > MAX_CODE {
                return Err("code too long".into());
            }
        }
        Command::Ports { udp } if udp.len() > MAX_PORTS => return Err("too many ports".into()),
        _ => {}
    }
    Ok(command)
}

fn check_name(name: &str) -> Result<(), String> {
    if clean_name(name) != name {
        return Err("bad name".into());
    }
    Ok(())
}

/// A display name as others see it: trimmed, without control characters, at
/// most [MAX_NAME] characters, and "Player" when nothing is left.
pub fn clean_name(name: &str) -> String {
    let name: String = name
        .trim()
        .chars()
        .filter(|c| !c.is_control())
        .take(MAX_NAME)
        .collect();
    if name.is_empty() {
        "Player".into()
    } else {
        name
    }
}

/// A player as the room lists it.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Player {
    pub name: String,
    pub address: String,
    /// `host` for the room's creator; `direct` or `relay` for how a member
    /// reaches it; `unknown` while that is not known yet.
    pub path: String,
    /// Its computer's own private addresses, which its games may name
    /// (LN13). None from a helper older than 0.2.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub aliases: Vec<std::net::Ipv4Addr>,
}

/// What the helper reports on standard output.
#[derive(Debug, Clone, PartialEq, Serialize)]
#[serde(tag = "event", rename_all = "lowercase")]
pub enum Event {
    /// The room's interface, once created.
    Iface {
        name: String,
    },
    Opened {
        code: String,
        address: String,
        prefix: u8,
        mtu: u16,
    },
    Joined {
        address: String,
        prefix: u8,
        mtu: u16,
    },
    Players {
        players: Vec<Player>,
    },
    /// Frames dropped because they didn't fit a datagram (LN5).
    Status {
        dropped: u64,
    },
    /// The room's creator left (LN4).
    Closed,
    Error {
        error: String,
    },
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn commands_parse() {
        assert_eq!(
            parse(r#"{"cmd":"join","name":"Dany","code":"abc"}"#),
            Ok(Command::Join {
                name: "Dany".into(),
                code: "abc".into()
            })
        );
        assert_eq!(parse(r#"{"cmd":"leave"}"#), Ok(Command::Leave));
        assert_eq!(
            parse(r#"{"cmd":"ports","udp":[6112,47624]}"#),
            Ok(Command::Ports {
                udp: vec![6112, 47624]
            })
        );
    }

    #[test]
    fn unknown_and_oversized_commands_are_refused() {
        assert!(parse(r#"{"cmd":"exec","path":"/bin/sh"}"#).is_err());
        assert!(parse("not json").is_err());
        assert!(parse(&"x".repeat(MAX_LINE + 1)).is_err());
        let long = "n".repeat(MAX_NAME + 1);
        assert!(parse(&format!(r#"{{"cmd":"open","name":"{long}","relay":"r"}}"#)).is_err());
        assert!(parse(r#"{"cmd":"open","name":"a\u0007b","relay":"r"}"#).is_err());
        let code = "c".repeat(MAX_CODE + 1);
        assert!(parse(&format!(r#"{{"cmd":"join","name":"a","code":"{code}"}}"#)).is_err());
        let ports = vec!["1"; MAX_PORTS + 1].join(",");
        assert!(parse(&format!(r#"{{"cmd":"ports","udp":[{ports}]}}"#)).is_err());
    }

    #[test]
    fn names_are_cleaned() {
        assert_eq!(clean_name("  Dany \n"), "Dany");
        assert_eq!(clean_name(""), "Player");
        assert_eq!(clean_name(&"é".repeat(40)).chars().count(), MAX_NAME);
    }

    #[test]
    fn events_are_tagged() {
        let line = serde_json::to_string(&Event::Status { dropped: 3 }).unwrap();
        assert_eq!(line, r#"{"event":"status","dropped":3}"#);
        assert_eq!(
            serde_json::to_string(&Event::Closed).unwrap(),
            r#"{"event":"closed"}"#
        );
    }
}
