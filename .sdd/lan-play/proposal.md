# lan-play: proposal

## Why

Friends on different internet connections can't play a Windows LAN game together. A LAN game only
sees players on its own network, and most connections (Starlink, mobile data, ETECSA) sit behind
carrier-grade NAT. The user wants Bodega itself to put them on one network:

- for several players;
- on any connection;
- for every LAN game;
- without asking anyone to install ZeroTier or Tailscale.

These are the decisions of 2026-12-16 in `exploration.md`.

## What

**Rooms.** One player opens a room in Bodega and passes its code by chat, and up to 7 others join
with it. Each player gets an address on a virtual Ethernet network (`10.78.N.0/24`) that carries
broadcasts, so a game sees the others as if they shared a LAN.

- **`bodega-lan`, a new helper in Rust** (`lan/`), shipped beside `bodega-cli`. It:
  - creates the network interface: a `feth` pair on the Mac, a TAP device on Linux;
  - joins the players' Bodegas with iroh (MIT OR Apache-2.0), which gives encrypted QUIC, direct
    when hole punching works and through a relay when it doesn't;
  - acts as the room's switch: Ethernet frames travel in QUIC datagrams through the room's
    creator.
- **Admin once.** Bodega copies the helper to a root-owned folder as set-user-ID root, after the
  system's password prompt.
  - The helper runs only while a room is open.
  - After creating the interface it runs the room as the user.
  - A small root parent stays only to remove the interface at the end.
- **The relay** is Bodega's own `iroh-relay`, on a small server the user rents, reachable from
  Cuba. A setting points Bodega at another. Bodega contacts nothing else for rooms.
- **The game's broadcasts.** macOS and Linux send a broadcast to 255.255.255.255 only out of the
  default interface. These broadcasts reach the room from bottles whose switch "LAN games in the
  room" is on:
  - from a Rosetta bottle, through patch 0031 (written and measured), which copies them to the
    room's interface;
  - from a Native bottle, and from every bottle on Linux, through the helper. It captures those
    sends on the default interface, keeps only the UDP ports the bottle's processes hold, and puts
    them into the room.
- **The engine and the CLI:**
  - install, uninstall, open, join and leave a room (`bodega lan …`);
  - the launch's variable;
  - the bottles' ports for the capture.
- **The app:**
  - a "Play with friends" page: install, open or join a room, the code, the players and whether
    each is direct or relayed, leave;
  - the switch in a bottle's Advanced section, on both engines and on Linux;
  - Ports, which names the room's address and lists it first.

## Out of scope

- A real network for anything but games: no internet through the room, and no routes beyond its
  subnet.
- Rooms that outlive their creator: the room ends when its creator leaves.
- Direct links between members (a mesh): every frame goes through the creator. Add it if relayed
  rooms turn out slow.
- Any change inside Mach9: its tree is never touched.
- ZeroTier and Tailscale detection, and the ZeroTier guide, which are dropped from the first
  direction.

## Impact

- **A new language in the repo:** Rust, for the helper only, with its `Cargo.lock`. `test.yml`
  runs `cargo test`, and `release-macos` and `release-linux` build it.
- **Root on the user's computer:** a set-user-ID helper in `/Library/PrivilegedHelperTools` (Mac)
  or `/usr/local/libexec/bodega` (Linux).
  - It reads commands only from its standard input.
  - It creates only its own interfaces.
  - It drops root before it touches the network.
- **A new host:** the relay. It goes in `docs/what-bodega-touches.md`, with what the helper does.
- **The engine build:** patch 0031 needs a new Wine build (`release-macos` with `build_engine`).
- **User work:**
  - renting the relay's server and its domain;
  - every check that needs root, a second computer or a friend.
- **Version:** 1.22.0, already raised in this branch.
- **Risks:**
  - `feth` is undocumented by Apple;
  - iroh's datagram size may force a small MTU;
  - some networks may block the relay's host from Cuba.

  The first milestone measures all three before the app is built.
