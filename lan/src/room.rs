//! Rooms (LN4) and their frames (LN5), over iroh.
//!
//! The creator is the room's switch: each member has one connection to it,
//! Ethernet frames travel in QUIC datagrams, and a bidirectional stream per
//! member carries the hello, the welcome and the players' list.

use std::{
    collections::HashMap,
    net::Ipv4Addr,
    sync::{
        Arc, Mutex,
        atomic::{AtomicU64, Ordering},
    },
    time::Duration,
};

use anyhow::{Result, bail};
use bytes::Bytes;
use data_encoding::BASE32_NOPAD;
use iroh::{
    Endpoint, EndpointAddr, RelayMode, RelayUrl,
    endpoint::{Connection, ConnectionError, RecvStream, SendStream, presets},
};
use serde::{Deserialize, Serialize, de::DeserializeOwned};
use tokio::{
    sync::{mpsc, watch},
    task::JoinSet,
    time::{sleep, timeout},
};

use crate::{
    alias,
    cmd::{Event, Player, clean_name},
    iface::Iface,
    subnet::{self, PREFIX},
    switch::{Port, Switch},
};

pub const ALPN: &[u8] = b"bodega-lan/1";
pub const MAX_PLAYERS: usize = 8;
/// The room's interfaces' MTU: a frame, 14 bytes more, must fit one datagram.
pub const MTU: u16 = 1100;
const FRAME_BUF: usize = 4096;
const MAX_MESSAGE: usize = 64 * 1024;
const TICK: Duration = Duration::from_secs(2);
const WAIT: Duration = Duration::from_secs(30);

// Application close codes.
const CLOSED: u32 = 1;
const WRONG_CODE: u32 = 2;
const FULL: u32 = 3;
const LEFT: u32 = 4;

/// What a room's code carries: how to reach its creator, and its secret.
#[derive(Serialize, Deserialize)]
pub struct Code {
    pub addr: EndpointAddr,
    pub secret: [u8; 16],
}

impl Code {
    pub fn encode(&self) -> String {
        let json = serde_json::to_vec(self).expect("a code serializes");
        BASE32_NOPAD.encode(&json).to_ascii_lowercase()
    }

    pub fn decode(text: &str) -> Option<Code> {
        let bytes = BASE32_NOPAD
            .decode(text.trim().to_ascii_uppercase().as_bytes())
            .ok()?;
        serde_json::from_slice(&bytes).ok()
    }
}

#[derive(Serialize, Deserialize)]
struct Hello {
    secret: [u8; 16],
    name: String,
    /// LN13; none from a helper older than 0.2.
    #[serde(default)]
    aliases: Vec<Ipv4Addr>,
}

#[derive(Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
enum ToMember {
    Welcome {
        address: Ipv4Addr,
        prefix: u8,
        mtu: u16,
        players: Vec<Player>,
    },
    Players {
        players: Vec<Player>,
    },
}

/// An endpoint that talks only to [relay], or to nobody but direct
/// addresses without one: no discovery services (LN6).
pub async fn endpoint(relay: Option<RelayUrl>) -> Result<Endpoint> {
    let mode = relay.map_or(RelayMode::Disabled, |url| RelayMode::custom([url]));
    Ok(Endpoint::builder(presets::Minimal)
        .alpns(vec![ALPN.to_vec()])
        .relay_mode(mode)
        .bind()
        .await?)
}

/// What a room needs from its surroundings.
pub struct Ctx<I> {
    pub iface: Arc<I>,
    pub events: mpsc::UnboundedSender<Event>,
    /// Frames captured on the default interface (LN7), sent into the room as
    /// if this computer had sent them on the room's interface.
    pub captured: mpsc::Receiver<Vec<u8>>,
    /// Turns true when Bodega asks to leave.
    pub leave: watch::Receiver<bool>,
    /// This computer's private addresses, announced to the room (LN13).
    pub aliases: Vec<Ipv4Addr>,
}

async fn write_message<T: Serialize>(stream: &mut SendStream, message: &T) -> Result<()> {
    let bytes = serde_json::to_vec(message)?;
    stream
        .write_all(&(bytes.len() as u32).to_be_bytes())
        .await?;
    stream.write_all(&bytes).await?;
    Ok(())
}

async fn read_message<T: DeserializeOwned>(stream: &mut RecvStream) -> Result<T> {
    let mut len = [0; 4];
    stream.read_exact(&mut len).await?;
    let len = u32::from_be_bytes(len) as usize;
    if len > MAX_MESSAGE {
        bail!("message too long");
    }
    let mut bytes = vec![0; len];
    stream.read_exact(&mut bytes).await?;
    Ok(serde_json::from_slice(&bytes)?)
}

/// Sends [frame] as a datagram, or counts it as dropped when it doesn't fit.
fn send_frame(conn: &Connection, frame: &[u8], dropped: &AtomicU64) {
    let fits = conn
        .max_datagram_size()
        .is_some_and(|max| frame.len() <= max);
    if !fits || conn.send_datagram(Bytes::copy_from_slice(frame)).is_err() {
        dropped.fetch_add(1, Ordering::Relaxed);
    }
}

fn path_of(conn: &Connection) -> String {
    let paths = conn.paths();
    let path = match paths.iter().find(|p| p.is_selected()) {
        Some(p) if p.is_relay() => "relay",
        Some(p) if p.is_ip() => "direct",
        _ => "unknown",
    };
    path.into()
}

fn close_code(reason: &ConnectionError) -> Option<u32> {
    match reason {
        ConnectionError::ApplicationClosed(close) => {
            u32::try_from(close.error_code.into_inner()).ok()
        }
        _ => None,
    }
}

// ---------------------------------------------------------------- creator

struct Member {
    name: String,
    aliases: Vec<Ipv4Addr>,
    host: u8,
    conn: Connection,
    ctl: Arc<tokio::sync::Mutex<SendStream>>,
    path: String,
}

struct HubState {
    members: HashMap<usize, Member>,
    switch: Switch,
    next: u8,
}

struct Hub<I> {
    iface: Arc<I>,
    events: mpsc::UnboundedSender<Event>,
    secret: [u8; 16],
    subnet: u8,
    name: String,
    aliases: Vec<Ipv4Addr>,
    max_players: usize,
    dropped: AtomicU64,
    state: Mutex<HubState>,
}

impl<I: Iface> Hub<I> {
    fn players(&self, state: &HubState) -> Vec<Player> {
        let mut members: Vec<&Member> = state.members.values().collect();
        members.sort_by_key(|m| m.host);
        let creator = Player {
            name: self.name.clone(),
            address: subnet::address(self.subnet, 1).to_string(),
            path: "host".into(),
            aliases: self.aliases.clone(),
        };
        std::iter::once(creator)
            .chain(members.into_iter().map(|m| Player {
                name: m.name.clone(),
                address: subnet::address(self.subnet, m.host).to_string(),
                path: m.path.clone(),
                aliases: m.aliases.clone(),
            }))
            .collect()
    }

    /// Tells this computer and every member who is in the room.
    async fn announce(&self) {
        let (players, ctls) = {
            let state = self.state.lock().unwrap();
            let ctls: Vec<_> = state.members.values().map(|m| m.ctl.clone()).collect();
            (self.players(&state), ctls)
        };
        let _ = self.events.send(Event::Players {
            players: players.clone(),
        });
        let message = ToMember::Players { players };
        for ctl in ctls {
            let _ = write_message(&mut *ctl.lock().await, &message).await;
        }
    }

    async fn forward(&self, from: Port, frame: &[u8]) {
        let (local, conns) = {
            let mut state = self.state.lock().unwrap();
            let ports: Vec<Port> = std::iter::once(Port::Local)
                .chain(state.members.keys().map(|id| Port::Member(*id)))
                .collect();
            let to = state.switch.route(from, frame, &ports);
            let conns: Vec<Connection> = to
                .iter()
                .filter_map(|port| match port {
                    Port::Member(id) => state.members.get(id).map(|m| m.conn.clone()),
                    Port::Local => None,
                })
                .collect();
            (to.contains(&Port::Local), conns)
        };
        for conn in &conns {
            send_frame(conn, frame, &self.dropped);
        }
        if local {
            let _ = self.iface.send(frame).await;
        }
    }

    async fn admit(self: Arc<Self>, conn: Connection) {
        let id = conn.stable_id();
        let Ok((send, mut recv)) = conn.accept_bi().await else {
            return;
        };
        let hello: Hello = match timeout(WAIT, read_message(&mut recv)).await {
            Ok(Ok(hello)) => hello,
            _ => return conn.close(LEFT.into(), b"no hello"),
        };
        if hello.secret != self.secret {
            return conn.close(WRONG_CODE.into(), b"wrong code");
        }
        // Held until the welcome is written, so no players' list goes first.
        let ctl = Arc::new(tokio::sync::Mutex::new(send));
        let mut guard = ctl.clone().lock_owned().await;
        let welcome = {
            let mut state = self.state.lock().unwrap();
            if state.members.len() + 1 >= self.max_players || state.next == u8::MAX {
                None
            } else {
                let host = state.next;
                state.next += 1;
                let member = Member {
                    name: clean_name(&hello.name),
                    aliases: alias::clean(&hello.aliases),
                    host,
                    conn: conn.clone(),
                    ctl: ctl.clone(),
                    path: path_of(&conn),
                };
                state.members.insert(id, member);
                Some(ToMember::Welcome {
                    address: subnet::address(self.subnet, host),
                    prefix: PREFIX,
                    mtu: MTU,
                    players: self.players(&state),
                })
            }
        };
        let Some(welcome) = welcome else {
            return conn.close(FULL.into(), b"full");
        };
        let welcomed = write_message(&mut guard, &welcome).await.is_ok();
        drop(guard);
        self.announce().await;
        if welcomed {
            while let Ok(frame) = conn.read_datagram().await {
                self.forward(Port::Member(id), &frame).await;
            }
        }
        {
            let mut state = self.state.lock().unwrap();
            state.members.remove(&id);
            state.switch.forget(Port::Member(id));
        }
        self.announce().await;
    }

    /// Every [TICK]: the members' paths, and the dropped frames.
    async fn refresh(&self, last_dropped: &mut u64) {
        let changed = {
            let mut state = self.state.lock().unwrap();
            let mut changed = false;
            for member in state.members.values_mut() {
                let path = path_of(&member.conn);
                changed |= path != member.path;
                member.path = path;
            }
            changed
        };
        if changed {
            self.announce().await;
        }
        let dropped = self.dropped.load(Ordering::Relaxed);
        if dropped != *last_dropped {
            *last_dropped = dropped;
            let _ = self.events.send(Event::Status { dropped });
        }
    }
}

/// Opens a room on [ep] and runs it until Bodega asks to leave; reaching the
/// creator at [addr]. [max_players] is [MAX_PLAYERS] but in tests.
pub async fn host<I: Iface>(
    ep: Endpoint,
    addr: EndpointAddr,
    name: &str,
    subnet: u8,
    ctx: Ctx<I>,
    max_players: usize,
) -> Result<()> {
    let secret: [u8; 16] = rand::random();
    let hub = Arc::new(Hub {
        iface: ctx.iface,
        events: ctx.events,
        secret,
        subnet,
        name: clean_name(name),
        aliases: alias::clean(&ctx.aliases),
        max_players,
        dropped: AtomicU64::new(0),
        state: Mutex::new(HubState {
            members: HashMap::new(),
            switch: Switch::default(),
            next: 2,
        }),
    });
    let _ = hub.events.send(Event::Opened {
        code: Code { addr, secret }.encode(),
        address: subnet::address(subnet, 1).to_string(),
        prefix: PREFIX,
        mtu: MTU,
    });
    hub.announce().await;

    let mut tasks = JoinSet::new();
    let (h, e) = (hub.clone(), ep.clone());
    tasks.spawn(async move {
        while let Some(incoming) = e.accept().await {
            let h = h.clone();
            tokio::spawn(async move {
                if let Ok(conn) = incoming.await {
                    h.admit(conn).await;
                }
            });
        }
    });
    let h = hub.clone();
    tasks.spawn(async move {
        let mut buf = vec![0; FRAME_BUF];
        while let Ok(n) = h.iface.recv(&mut buf).await {
            h.forward(Port::Local, &buf[..n]).await;
        }
    });
    let (h, mut captured) = (hub.clone(), ctx.captured);
    tasks.spawn(async move {
        while let Some(frame) = captured.recv().await {
            h.forward(Port::Local, &frame).await;
        }
    });
    let h = hub.clone();
    tasks.spawn(async move {
        let mut last = 0;
        loop {
            sleep(TICK).await;
            h.refresh(&mut last).await;
        }
    });

    let mut leave = ctx.leave;
    let _ = leave.wait_for(|leave| *leave).await;
    let conns: Vec<Connection> = hub
        .state
        .lock()
        .unwrap()
        .members
        .values()
        .map(|m| m.conn.clone())
        .collect();
    for conn in conns {
        conn.close(CLOSED.into(), b"closed");
    }
    tasks.abort_all();
    ep.close().await;
    Ok(())
}

// ----------------------------------------------------------------- member

/// Joins the room of [code] and runs until Bodega asks to leave or the room
/// ends. [overlaps] says whether a subnet overlaps this computer's networks.
pub async fn join<I: Iface>(
    ep: Endpoint,
    code: &str,
    name: &str,
    ctx: Ctx<I>,
    overlaps: impl Fn(u8) -> bool,
) -> Result<()> {
    let events = ctx.events.clone();
    let fail = |error: &str| {
        let _ = events.send(Event::Error {
            error: error.into(),
        });
    };
    let Some(code) = Code::decode(code) else {
        fail("bad-code");
        return Ok(());
    };
    let conn = match timeout(WAIT, ep.connect(code.addr, ALPN)).await {
        Ok(Ok(conn)) => conn,
        _ => {
            fail("connect");
            ep.close().await;
            return Ok(());
        }
    };
    let welcome = async {
        let (mut send, mut recv) = conn.open_bi().await?;
        write_message(
            &mut send,
            &Hello {
                secret: code.secret,
                name: clean_name(name),
                aliases: ctx.aliases.clone(),
            },
        )
        .await?;
        match read_message(&mut recv).await? {
            ToMember::Welcome {
                address,
                prefix,
                mtu,
                players,
            } => Ok((send, recv, address, prefix, mtu, players)),
            ToMember::Players { .. } => bail!("no welcome"),
        }
    };
    let (_send, mut recv, address, prefix, mtu, players) = match timeout(WAIT, welcome).await {
        Ok(Ok(welcome)) => welcome,
        _ => {
            let reason = timeout(Duration::from_secs(2), conn.closed()).await;
            fail(match reason.ok().as_ref().and_then(close_code) {
                Some(WRONG_CODE) => "wrong-code",
                Some(FULL) => "full",
                Some(CLOSED) => "closed",
                _ => "connect",
            });
            ep.close().await;
            return Ok(());
        }
    };
    let [a, b, subnet, _] = address.octets();
    if [a, b] != [10, 78] || prefix != PREFIX || overlaps(subnet) {
        conn.close(LEFT.into(), b"overlap");
        fail("overlap");
        ep.close().await;
        return Ok(());
    }
    let _ = events.send(Event::Joined {
        address: address.to_string(),
        prefix,
        mtu,
    });
    let _ = events.send(Event::Players { players });

    let dropped = Arc::new(AtomicU64::new(0));
    let mut tasks = JoinSet::new();
    let e = events.clone();
    tasks.spawn(async move {
        while let Ok(ToMember::Players { players }) = read_message(&mut recv).await {
            let _ = e.send(Event::Players { players });
        }
    });
    let (c, i, d) = (conn.clone(), ctx.iface.clone(), dropped.clone());
    tasks.spawn(async move {
        let mut buf = vec![0; FRAME_BUF];
        while let Ok(n) = i.recv(&mut buf).await {
            send_frame(&c, &buf[..n], &d);
        }
    });
    let (c, i) = (conn.clone(), ctx.iface.clone());
    tasks.spawn(async move {
        while let Ok(frame) = c.read_datagram().await {
            let _ = i.send(&frame).await;
        }
    });
    let (c, d, mut captured) = (conn.clone(), dropped.clone(), ctx.captured);
    tasks.spawn(async move {
        while let Some(frame) = captured.recv().await {
            send_frame(&c, &frame, &d);
        }
    });
    let (e, d) = (events.clone(), dropped.clone());
    tasks.spawn(async move {
        let mut last = 0;
        loop {
            sleep(TICK).await;
            let now = d.load(Ordering::Relaxed);
            if now != last {
                last = now;
                let _ = e.send(Event::Status { dropped: now });
            }
        }
    });

    let mut leave = ctx.leave;
    tokio::select! {
        _ = leave.wait_for(|leave| *leave) => conn.close(LEFT.into(), b"left"),
        reason = conn.closed() => {
            if close_code(&reason) == Some(CLOSED) {
                let _ = events.send(Event::Closed);
            } else {
                fail("lost");
            }
        }
    }
    tasks.abort_all();
    ep.close().await;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::iface::{MemHost, MemIface, mem};
    use tokio::{sync::mpsc::UnboundedReceiver, task::JoinHandle};

    /// A player in a test: its computer's side of the interface, its events,
    /// and its leave switch.
    struct Side {
        os: MemHost,
        events: UnboundedReceiver<Event>,
        leave: watch::Sender<bool>,
        _captured: mpsc::Sender<Vec<u8>>,
        task: JoinHandle<Result<()>>,
    }

    type Parts = (
        Ctx<MemIface>,
        MemHost,
        UnboundedReceiver<Event>,
        watch::Sender<bool>,
        mpsc::Sender<Vec<u8>>,
    );

    fn ctx() -> Parts {
        let (iface, os) = mem();
        let (events, rx) = mpsc::unbounded_channel();
        let (leave, leave_rx) = watch::channel(false);
        let (captured, captured_rx) = mpsc::channel(16);
        let ctx = Ctx {
            iface: Arc::new(iface),
            events,
            captured: captured_rx,
            leave: leave_rx,
            aliases: vec![],
        };
        (ctx, os, rx, leave, captured)
    }

    async fn local_endpoint() -> (Endpoint, EndpointAddr) {
        let ep = endpoint(None).await.unwrap();
        let port = ep
            .bound_sockets()
            .into_iter()
            .find(|s| s.is_ipv4())
            .unwrap()
            .port();
        let addr = EndpointAddr::new(ep.id()).with_ip_addr((Ipv4Addr::LOCALHOST, port).into());
        (ep, addr)
    }

    async fn open(max_players: usize) -> (Side, String) {
        let (ep, addr) = local_endpoint().await;
        let (ctx, os, events, leave, captured) = ctx();
        let task = tokio::spawn(async move { host(ep, addr, "Host", 42, ctx, max_players).await });
        let mut side = Side {
            os,
            events,
            leave,
            _captured: captured,
            task,
        };
        let Event::Opened { code, address, .. } =
            next(&mut side.events, |e| matches!(e, Event::Opened { .. })).await
        else {
            unreachable!()
        };
        assert_eq!(address, "10.78.42.1");
        (side, code)
    }

    async fn join_with(code: &str, name: &str) -> Side {
        join_announcing(code, name, vec![]).await
    }

    async fn join_announcing(code: &str, name: &str, aliases: Vec<Ipv4Addr>) -> Side {
        let (ep, _) = local_endpoint().await;
        let (mut ctx, os, events, leave, captured) = ctx();
        ctx.aliases = aliases;
        let (code, name) = (code.to_string(), name.to_string());
        let task = tokio::spawn(async move { join(ep, &code, &name, ctx, |_| false).await });
        Side {
            os,
            events,
            leave,
            _captured: captured,
            task,
        }
    }

    async fn next(events: &mut UnboundedReceiver<Event>, want: impl Fn(&Event) -> bool) -> Event {
        timeout(Duration::from_secs(20), async {
            loop {
                let event = events.recv().await.expect("events end");
                if want(&event) {
                    return event;
                }
            }
        })
        .await
        .expect("the event comes")
    }

    async fn players(side: &mut Side, count: usize) -> Vec<Player> {
        let Event::Players { players } = next(
            &mut side.events,
            |e| matches!(e, Event::Players { players } if players.len() == count),
        )
        .await
        else {
            unreachable!()
        };
        players
    }

    async fn frame_on(os: &mut MemHost) -> Vec<u8> {
        timeout(Duration::from_secs(10), os.recv.recv())
            .await
            .expect("a frame comes")
            .unwrap()
    }

    async fn nothing_on(os: &mut MemHost) {
        sleep(Duration::from_millis(300)).await;
        assert!(os.recv.try_recv().is_err(), "no frame expected");
    }

    fn frame(dst: [u8; 6], src: [u8; 6], fill: u8) -> Vec<u8> {
        [&dst[..], &src[..], &[0x08, 0x00], &[fill; 60]].concat()
    }

    const ALL: [u8; 6] = [0xff; 6];
    const MAC_A: [u8; 6] = [2, 0, 0, 0, 0, 0xa];
    const MAC_B: [u8; 6] = [2, 0, 0, 0, 0, 0xb];

    // LN13: a player's private addresses reach the others in the list, kept
    // private.
    #[tokio::test(flavor = "multi_thread")]
    async fn the_players_list_carries_their_private_addresses() {
        let (mut h, code) = open(MAX_PLAYERS).await;
        let wifi = Ipv4Addr::new(192, 168, 1, 101);
        let mut a = join_announcing(&code, "Ana", vec![wifi, Ipv4Addr::new(8, 8, 8, 8)]).await;
        let list = players(&mut h, 2).await;
        assert!(list[0].aliases.is_empty());
        assert_eq!(list[1].aliases, [wifi]);
        assert_eq!(players(&mut a, 2).await[1].aliases, [wifi]);
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn a_room_lists_its_players_and_switches_their_frames() {
        let (mut h, code) = open(MAX_PLAYERS).await;
        let mut a = join_with(&code, "Ana").await;
        let Event::Joined {
            address,
            prefix,
            mtu,
        } = next(&mut a.events, |e| matches!(e, Event::Joined { .. })).await
        else {
            unreachable!()
        };
        assert_eq!((address.as_str(), prefix, mtu), ("10.78.42.2", 24, MTU));
        let mut b = join_with(&code, "  Beto\n").await;
        let list = players(&mut h, 3).await;
        let names: Vec<_> = list
            .iter()
            .map(|p| (p.name.as_str(), p.address.as_str()))
            .collect();
        assert_eq!(
            names,
            [
                ("Host", "10.78.42.1"),
                ("Ana", "10.78.42.2"),
                ("Beto", "10.78.42.3")
            ]
        );
        assert_eq!(list[0].path, "host");
        players(&mut a, 3).await;
        players(&mut b, 3).await;

        // A broadcast from Ana reaches the creator and Beto, not Ana.
        let hello = frame(ALL, MAC_A, 1);
        a.os.send.send(hello.clone()).unwrap();
        assert_eq!(frame_on(&mut h.os).await, hello);
        assert_eq!(frame_on(&mut b.os).await, hello);
        nothing_on(&mut a.os).await;

        // Once Beto has spoken, a frame for him reaches only him.
        let answer = frame(ALL, MAC_B, 2);
        b.os.send.send(answer.clone()).unwrap();
        assert_eq!(frame_on(&mut a.os).await, answer);
        assert_eq!(frame_on(&mut h.os).await, answer);
        let private = frame(MAC_B, MAC_A, 3);
        a.os.send.send(private.clone()).unwrap();
        assert_eq!(frame_on(&mut b.os).await, private);
        nothing_on(&mut h.os).await;

        // Captured broadcasts go to the others, not back to this computer.
        let captured = frame(ALL, MAC_A, 4);
        a._captured.send(captured.clone()).await.unwrap();
        assert_eq!(frame_on(&mut b.os).await, captured);
        assert_eq!(frame_on(&mut h.os).await, captured);
        nothing_on(&mut a.os).await;

        // Ana leaves; then the creator closes the room.
        a.leave.send(true).unwrap();
        players(&mut h, 2).await;
        players(&mut b, 2).await;
        h.leave.send(true).unwrap();
        next(&mut b.events, |e| *e == Event::Closed).await;
        for side in [a, b, h] {
            timeout(Duration::from_secs(10), side.task)
                .await
                .unwrap()
                .unwrap()
                .unwrap();
        }
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn a_wrong_code_and_a_full_room_are_refused() {
        let (mut h, code) = open(2).await;
        let mut wrong = Code::decode(&code).unwrap();
        wrong.secret[0] ^= 1;
        let mut w = join_with(&wrong.encode(), "W").await;
        assert_eq!(
            next(&mut w.events, |_| true).await,
            Event::Error {
                error: "wrong-code".into()
            }
        );

        let mut a = join_with(&code, "A").await;
        next(&mut a.events, |e| matches!(e, Event::Joined { .. })).await;
        players(&mut h, 2).await;
        let mut b = join_with(&code, "B").await;
        assert_eq!(
            next(&mut b.events, |_| true).await,
            Event::Error {
                error: "full".into()
            }
        );

        let mut c = join_with("not a code", "C").await;
        assert_eq!(
            next(&mut c.events, |_| true).await,
            Event::Error {
                error: "bad-code".into()
            }
        );
        h.leave.send(true).unwrap();
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn a_frame_too_big_for_a_datagram_is_dropped_and_counted() {
        let (_h, code) = open(MAX_PLAYERS).await;
        let mut a = join_with(&code, "A").await;
        next(&mut a.events, |e| matches!(e, Event::Joined { .. })).await;
        a.os.send
            .send(
                frame(ALL, MAC_A, 0)
                    .into_iter()
                    .cycle()
                    .take(3000)
                    .collect(),
            )
            .unwrap();
        assert_eq!(
            next(&mut a.events, |e| matches!(e, Event::Status { .. })).await,
            Event::Status { dropped: 1 }
        );
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn a_member_whose_network_overlaps_the_room_refuses_it() {
        let (_h, code) = open(MAX_PLAYERS).await;
        let (ep, _) = local_endpoint().await;
        let (ctx, _os, mut events, _leave, _captured) = ctx();
        tokio::spawn(async move { join(ep, &code, "A", ctx, |subnet| subnet == 42).await });
        assert_eq!(
            next(&mut events, |_| true).await,
            Event::Error {
                error: "overlap".into()
            }
        );
    }

    /// Room for a frame right after connecting, and once the path is probed.
    async fn datagram_sizes(
        server: Endpoint,
        client: Endpoint,
        addr: EndpointAddr,
    ) -> (usize, usize, String) {
        let accept = tokio::spawn(async move { server.accept().await.unwrap().await.unwrap() });
        let conn = client.connect(addr, ALPN).await.unwrap();
        let first = conn.max_datagram_size().unwrap();
        let path = path_of(&conn);
        let _ = accept.await;
        sleep(Duration::from_secs(3)).await;
        (first, conn.max_datagram_size().unwrap(), path)
    }

    /// The room's MTU fits a datagram from the first packet on (T3).
    #[tokio::test(flavor = "multi_thread")]
    async fn the_mtu_fits_the_first_datagram() {
        let (server, addr) = local_endpoint().await;
        let (client, _) = local_endpoint().await;
        let (first, later, _) = datagram_sizes(server, client, addr).await;
        eprintln!("max_datagram_size on 127.0.0.1: {first} at first, {later} later");
        assert!(usize::from(MTU) + 14 <= first);
    }

    /// Run by hand (`cargo test -- --ignored`): the same through n0's
    /// public relay, which allows tests, or the one `BODEGA_TEST_RELAY` names.
    #[tokio::test(flavor = "multi_thread")]
    #[ignore = "reaches a relay over the internet"]
    async fn the_mtu_fits_a_relayed_datagram() {
        let relay: RelayUrl = std::env::var("BODEGA_TEST_RELAY")
            .unwrap_or_else(|_| "https://use1-1.relay.n0.iroh.link./".into())
            .parse()
            .unwrap();
        let server = endpoint(Some(relay.clone())).await.unwrap();
        let client = endpoint(Some(relay.clone())).await.unwrap();
        server.online().await;
        let addr = EndpointAddr::new(server.id()).with_relay_url(relay);
        let (first, later, path) = datagram_sizes(server, client, addr).await;
        eprintln!("max_datagram_size via relay ({path}): {first} at first, {later} later");
        assert!(usize::from(MTU) + 14 <= first);
    }
}
