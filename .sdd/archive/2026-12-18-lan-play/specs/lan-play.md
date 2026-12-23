# Spec: lan-play

For Windows, see `.sdd/windows-rooms/specs/windows-rooms.md`, which amends LN1, LN2, LN3, LN7, LN8, LN9, LN11, LN12 and LN13.

Bodega's own virtual LAN: rooms. Each requirement has scenarios that can be checked.

- **(agent):** an agent checks it, with tests or headless.
- **(user):** it needs root, a second computer or a friend, so the user checks it.

## LN1 Installing the helper

`bodega-lan` ships inside Bodega:

- Mac: `Bodega.app/Contents/MacOS/bodega-lan`;
- Linux: beside `bodega-cli`.

Installing copies it to a root-owned folder, owned by root with mode `4755`:

- Mac: `/Library/PrivilegedHelperTools/bodega-lan`;
- Linux: `/usr/local/libexec/bodega/bodega-lan`.

The copy happens after the system's own password prompt:

- Mac: `osascript … with administrator privileges`;
- Linux: `pkexec`. Without `pkexec`, Bodega shows the `sudo` command to run, and copies nothing
  itself.

Bodega never asks for, sees or stores the password.

- The helper is **installed** when that file exists, is owned by root, has the set-user-ID bit,
  and its `--version` equals the shipped one's. Otherwise it needs installing again, which is the
  case after an update that changed it.
- **Uninstalling** removes the file, after the same prompt.

Scenarios:

- (agent) With a fake install folder, the copy's mode is `4755` and "installed" turns true. A
  different `--version` turns it false.
- (agent) The commands Bodega would run for the prompt name only the shipped file and the target
  path, quoted.
- (user) On the Mac and on Linux: install asks for the password once, then rooms open without
  asking again. Uninstall removes the file.

## LN2 The helper's privileges

As root, the helper:

1. removes any interface it left behind earlier (see LN3);
2. creates the room's interface, and on a capture-mode host (LN7) opens the capture socket;
3. forks.

The child drops to the real user (`setgid`, then `setuid`) and checks that it can't regain root.
Then it runs the room: iroh, frames, and commands on standard input.

The parent keeps root only to:

- configure the interface once, from the child's first line: the room's address and MTU;
- add the routes LN7 and LN13 allow, after its own checks, as the child asks;
- wait for the child, then remove the interface, which takes its routes with it, and exit.

The helper ignores its environment and takes no paths from anyone. It reads only JSON lines on
standard input, and writes JSON lines on standard output.

Scenarios:

- (agent) Unit test: the command parser rejects unknown commands and over-long fields.
- (user) While in a room, `ps -o user,command` shows the child as the user and the parent as
  root.
- (user) Killing the child, or quitting Bodega, removes the interface within a second.
- (user) After a forced kill of both processes, the next start removes the leftover interface.

## LN3 The room's interface

- **Mac:** a `feth` pair. The helper tries pairs from `feth7800`/`feth7801` up to
  `feth7898`/`feth7899`, an even and an odd unit, and takes the first free one. The even unit
  gets the address; the odd one carries the frames. Leftovers are any `feth78NN`.
- **Linux:** a TAP device, `bodega0` (or `bodega1`… when taken). Leftovers are any `bodegaN` TAP
  device.
- **Address:**
  - The creator picks `10.78.N.0/24`, with `N` chosen at random among the values that overlap no
    local interface's subnet. The creator takes `.1`.
  - Members get `.2`, `.3`, … in join order, assigned by the creator.
  - A member whose own interfaces overlap the room's subnet refuses to join, and says why.
- **Flags:** the interface is up, has `IFF_BROADCAST`, and its MTU is 1100, which T3
  measured to fit a QUIC datagram from the first packet, relayed or direct (LN5).

Scenarios:

- (agent) Unit test: the subnet choice skips overlapping subnets, and member numbering is in join
  order.
- (user) `ifconfig feth7800` (Mac) or `ip addr show bodega0` (Linux) shows the address, the
  broadcast address and the MTU.

## LN4 Rooms

- **Open a room.** It returns a code, an iroh ticket that carries:
  - the creator's endpoint id;
  - the relay's URL;
  - a 16-byte random secret.

  The code is text, copied by chat.
- **Join with a code.** The member connects to the creator through iroh, directly or through the
  relay, and sends the secret and a display name of at most 32 characters.
  - The creator accepts up to 8 players, itself included.
  - A wrong secret gets "wrong code". A ninth player gets "room full".
- **The players.** Each player's helper reports the list on standard output: name, room address,
  and whether the path to the creator is direct or relayed. The creator sees each member's path.
- **Leaving.** A member who leaves drops out of everyone's list. When the creator leaves, the
  room ends for all with "the room was closed".

Scenarios (agent: in one process, three helpers' room logic over iroh on local addresses, with
in-memory interfaces and no relay):

- Open, join with the code: both list two players.
- A wrong secret is refused. With 8 in, the ninth is refused.
- A member leaves: the others' lists shrink. The creator leaves: the members report the room
  closed.
- (user) Two computers on different connections join: the path shows direct or relayed, and the
  room works either way.

## LN5 Frames

- Each Ethernet frame read from the interface travels in one QUIC datagram, member to creator.
- The creator is the switch. It learns each member's MAC addresses from their frames' source,
  then:
  - sends broadcast and multicast frames to every other player, and to its own interface;
  - sends a unicast frame to the player whose MAC address it is, or to everyone while that
    address is unknown;
  - never sends a frame back to its sender.
- A frame larger than the path's datagram limit is dropped, and the drop counted in the status.

Scenarios:

- (agent) Three players: a broadcast from A reaches B, C and only them. A unicast from A to B's
  MAC address reaches only B, once B has sent a frame. Nothing comes back to A.
- (agent) A frame over the limit is dropped and counted.
- (user) Between two computers, `ping 10.78.N.1` from the member answers. The Go probe's
  broadcast to `10.78.N.255` arrives on the other side.

## LN6 What the helper contacts

- **The relay:** the one in the code. A room is opened with Bodega's relay, or the one the
  user's settings name.
- **Players' addresses**, learned through the relay, for hole punching.
- Nothing else: no n0 discovery, DNS publishing or pkarr services, and DNS only for the relay's
  host.
- The traffic is QUIC, encrypted end to end. The relay sees only addresses and encrypted bytes.

The first release, 1.22.0, uses n0's public relay (`lanRelay`). That is the user's decision of
2026-12-17:

- n0 recommends its public relays for development and hobby use, not production. It limits them
  by the traffic of everyone using them, with numbers it doesn't publish, and promises no uptime;
- so the release notes call rooms a beta;
- Bodega's own relay comes later (T14). A member uses the relay in the room's code, so a room
  opened with the new relay works for players on older versions too;
- until then, `<data folder>/lan/relay` names another relay for the rooms a computer opens.

Scenarios:

- (agent) The endpoint is built with no discovery services, and with the relay map holding only
  the configured URL.
- (user) While a room is open, `lsof -i -n -P` for the helper shows only the relay's address and
  the players'.

## LN7 The game's broadcasts reach the room

Only from bottles whose switch is on (LN8), and only while the computer is in a room.

**A Rosetta bottle (Mac).**

- The launch gets `BODEGA_LAN_IFACES=<room interface>` (the even `feth`), and its log says
  `LAN play: feth7800`. Patch 0031 copies the bottle's 255.255.255.255 sends there.
- Launched with no room open: no variable, and the log says `LAN play: no room`. The room must
  be open before the game.

**A Native bottle (Mac), and every bottle on Linux.**

- The helper captures, on the interface the kernel sends 255.255.255.255 out, outgoing UDP to
  255.255.255.255:
  - with BPF on the Mac;
  - with `AF_PACKET` on Linux.
- It keeps only the sends from a source port that one of those bottles' processes holds. Every
  2 s the engine sends the helper that set of ports, read as Ports reads them (AP12).
- It puts each kept send into the room as a broadcast frame from the player's room address, with
  the source rewritten and the checksums recomputed.
- The original still goes to the real LAN, as it does today.

**A VPN as the default route** (found 2026-12-16 on the user's Mac, ProtonVPN's `utun4`). A
tunnel has no `IFF_BROADCAST`, so macOS refuses every send to 255.255.255.255 with
`EADDRNOTAVAIL`, and Linux sends it into the tunnel. Neither the patch nor the capture sees a
copy. When the room opens on such a host:

- the helper captures nothing;
- once the room's address is set, it routes 255.255.255.255 to the room's interface:
  - on the Mac, through the routing socket, the route configd keeps for the primary interface
    (255.255.255.255/32, cloning) is replaced by the same route to the room's interface. The
    kernel refuses a host route there (`EINVAL`), and route(8) can't write the address;
  - `ip route replace 255.255.255.255/32 dev <iface>` on Linux;
- the kernel drops that route with the interface when the room ends;
- every program's limited broadcasts then reach the room's interface. The helper passes on to
  the room only those of the bottles above, by the same source-port check, and drops the rest;
- the check runs when the room opens: a VPN switched on or off later needs the room reopened.
- the check asks which interface carries 255.255.255.255 under the system's policy routing (on
  Linux, `ip -4 route get 255.255.255.255`), not only the main table's default route: Mullvad
  leaves `wlan0` as the main default and sends broadcasts through its own table by `ip rule`,
  which `/proc/net/route` hides.

**Anything else** is never captured or copied: other programs, and bottles with the switch off.

The patch's own requirement, checked headless on 2026-12-16 and recorded in the patch's header:

- a copy happens only after a successful IPv4 send to 255.255.255.255;
- only from a socket not bound to one interface, with the variable set;
- only to the listed interfaces that are up and have `IFF_BROADCAST`;
- copies are best effort, and the game's send returns what it would have.

Scenarios:

- (agent) `lanEnv`: switch on and a room open gives the variable and the line. On, no room: the
  "no room" line only. Off, or a Native bottle: nothing.
- (agent) The ports set: Native bottles on the Mac and every bottle on Linux, switch on, running
  ones only.
- (agent) Unit test, capture filter: only UDP, to 255.255.255.255, from a listed port, from this
  computer's own address. The rewritten frame's checksums are right.
- (agent) Already measured: patch 0031 with the variable gives `+1002` packets on the named
  interface, and `+0` without it (patch header).
- (user) Rosetta, Mach9 and Linux: the Go probe broadcasting to 255.255.255.255 from a bottle
  with the switch on reaches the other computer. With the switch off, it doesn't.

## LN8 The switch

In a bottle's Advanced section: "LAN games in the room", off by default, saved as `lanPlay` in
`settings.json` (only when on).

- It is shown on the Mac, on both engines, and on Linux: capability `lanPlay`, true on both.
- Its note:
  - in a room: "Its LAN games reach your room's players. Open the room before the game.";
  - not in a room: "Open a room in Play with friends first."

Scenarios:

- (agent) It is shown for a Rosetta bottle, a Native one and on Linux. A tap sends the
  set-LAN-play event, and the repository gets `lanPlay: true`.
- (agent) Each note matches the room state.

## LN9 The app: Play with friends

A page in the sidebar, "Play with friends".

- **Helper not installed:** it says why the password is needed, in one paragraph, with an
  "Install" button. On Linux without `pkexec` it shows the command to run.
- **No room:**
  - "Open a room", with your name;
  - "Join", with a code and your name. The name is remembered.
- **In a room:**
  - the code with Copy (creator only);
  - the players: name, room address, direct or relayed;
  - "Leave", which asks first when you are the creator, because the room ends for all.
- **Errors**, each in plain words: wrong code, room full, the room was closed, the relay can't be
  reached, and the subnet overlaps your network.
- Quitting Bodega leaves the room.

Scenarios:

- (agent) Widget tests for each state and error, in English and Spanish, with a fake repository.
- (user) On both computers the page goes from install to a shared room and back.

## LN10 Ports

The Ports dialog's address header lists the room's address first, named "Bodega room" instead of
its interface. Copy (AP10) copies it while a room is open. ZeroTier and Tailscale naming, and
the guide, are gone.

Scenarios:

- (agent) With a room open, the room's address comes first and is named "Bodega room". Copy
  copies `10.78.N.x:<port>`.

## LN11 The CLI

- `bodega lan install`: the same prompt and copy as LN1.
- `bodega lan uninstall`.
- `bodega lan open [--name N]`: prints the code and the players, and stays until Ctrl-C.
- `bodega lan join <code> [--name N]`: the same, as a member.

These are for the user's checks on computers without the app's page yet, and on Linux.

Scenarios:

- (agent) Argument parsing.
- (agent) `open` and `join` fail with "install the helper first" when it isn't installed.

## LN13 The addresses a game names

Found on 2026-12-16 with Blur: a Linux host with Mullvad, the Mac joining. The match showed up,
but joining said it couldn't connect to the host. The host's answer to the search names the
addresses to connect to, at most three: `192.168.1.101` (its Wi-Fi), `172.18.0.1` (a bridge) and
`10.131.48.216` (Mullvad). The room's came fourth and was left out, and the Mac reaches none of
the three. With only Wi-Fi and the room on the host, the join worked. Many LAN games name their
addresses like this.

- **Each player announces its private addresses.**
  - Its IPv4 addresses in 10/8, 172.16/12, 192.168/16 and 100.64/10, except the room's
    interface's and the rooms' 10.78/16, at most 8.
  - Read when the room is opened or joined: a VPN switched on later needs the room reopened.
  - A member sends them in its hello. The players' list carries each player's (`aliases`).
  - A helper older than 0.2 announces none.
- **Each helper routes the other players' aliases into the room.**
  - It skips its own addresses, and any address two players announce.
  - The child asks the parent for a host route through that player's room address.
  - The parent adds it only if all of these hold:
    - the address is private;
    - it routes through another address in this player's room;
    - it isn't one of this computer's addresses;
    - this computer otherwise reaches it only by a default route (`route -n get` on the Mac,
      `ip route show table all match` on Linux): the system's own, or a VPN's halves. So never
      its own networks, its router, or anything a VPN or a bridge routes specially;
    - it routes fewer than 64 already.
  - The commands: `route -n add -host <alias> <player>` on the Mac, `ip route replace
    <alias>/32 via <player> dev <iface>` on Linux.
  - The parent removes, when asked, only the routes it added. The kernel drops all of them with
    the interface.
- **Into the room**, a UDP datagram to an alias from a port the bottles hold (the LN7 set)
  goes to that player's room address. The helper records the flow: both ports and the player.
- **Anything else to an alias is dropped.** No other program's traffic reaches a player through
  an alias.
- **From the room**, a UDP datagram from that player's room address on a recorded flow reaches
  this computer from the alias. The checksums are recomputed both ways.
- So the game talks to the address it was told, and the other computer sees ordinary room
  traffic.
- Limits:
  - UDP only. TCP to an alias is dropped;
  - a member who announces another program's address, such as a VPN's DNS server, can stop this
    computer's traffic to it while the room is open, never read it. Rooms are for people you
    trust;
  - the players learn each other's private addresses, which these games send anyway;
  - the filter runs in the child, which runs as the user. On a computer that several people use,
    whoever runs the helper could read the others' traffic to such an address while their room
    is open, as they could already read the others' limited broadcasts behind a VPN (LN7). The
    helper is meant for one person's computer.

Scenarios:

- (agent) Unit tests:
  - which addresses count as private;
  - which aliases a helper routes;
  - the translation out and back, with the checksums;
  - only the bottles' UDP reaches an alias;
  - the parent's checks, with the route answers of both systems.
- (agent) Room test: the players' list carries each player's private addresses.
- (user) Blur, with Mullvad on the Linux host and a VPN on the Mac: joining works both ways.

## LN12 Repo

- `lan/`: the Rust crate `bodega-lan`, GPL-3.0-or-later, with `Cargo.lock`. Each dependency's
  license is GPL-3.0-compatible.
- `test.yml` runs `cargo test`.
- `tool/package_macos.sh` and `tool/package_linux.sh` build the helper and ship it:
  `aarch64-apple-darwin` (signed ad hoc with the app) and `x86_64-unknown-linux-gnu`.
- `lan/relay/README.md`: how the user runs `iroh-relay` on a server.
- `docs/what-bodega-touches.md`: the relay's host, the helper (where it is installed, that it
  starts as root, what it creates and captures), and that the room's traffic goes only to its
  players.
- `.sdd/app-ports/spec.md` AP6, AP10 and AP11: the room's address.
- Text: in `app_en.arb` and `app_es.arb`, worded only in `app/`.
- The version: 1.22.0, and `tool/version.sh check` passes.

Scenarios:

- (agent) `cargo test`, `flutter analyze`, `flutter test`, `tool/check_layers.sh`, and the
  engine's `dart analyze` and `dart test` all pass.
