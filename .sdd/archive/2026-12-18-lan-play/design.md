# lan-play: design

## 1. The helper (`lan/`, Rust)

One binary, `bodega-lan`, with its modules:

- `main.rs`: `--version`, else the helper.
- `helper.rs`: privileges (LN2). Root setup, fork, drop in the child, wait and clean up in the
  parent; the child's tokio runtime, its commands and events.
- `cmd.rs`: the JSON lines, both ways, and the player name's cleaning.
- `platform.rs`: the interface per system through `tun-rs` (`Layer::L2`): a feth pair on the
  Mac, a TAP device on Linux. Leftover removal, the default interface, and the one-room lock
  (`/var/run/bodega-lan.lock`, `/run/bodega-lan.lock`).
- `iface.rs`: the `Iface` trait, which reads and writes Ethernet frames, for `tun-rs`'s
  `AsyncDevice` and, in tests, an in-memory pair.
- `room.rs`: the protocol (LN4, LN5), over an iroh `Endpoint` and any `Iface`.
- `switch.rs`: the switch.
- `subnet.rs`: the subnet choice and this computer's networks.
- `capture.rs`: the broadcast capture (LN7). BPF on the Mac and `AF_PACKET` on Linux, both
  through `libc`. The filter and the rewrite are pure functions, tested on their own. It also has
  `Guarded`, the room's interface minus the limited broadcasts the port check refuses, for a VPN
  host, where the route sends every program's 255.255.255.255 to the room's interface.
- `alias.rs`: the addresses a game names (LN13). `Aliased` wraps `Guarded`: to another player's
  alias it lets through only a bottle's UDP, to that player's room address, and brings the
  replies back from the alias; a table of flows keyed by both ports and the player. Which aliases
  to route is a pure function of the players' list. The parent adds each route after its own
  checks (`apply_route`); the child asks through the same pipe as the address.

**The helper's lines** (one JSON object per line):

- In, `cmd`: `{"cmd":"open","name","relay"}` or `{"cmd":"join","name","code"}` first, then
  `{"cmd":"ports","udp":[…]}` any time, and `{"cmd":"leave"}`. The end of standard input leaves
  too.
- Out, `event`: `iface {name}`, `opened {code, address, prefix, mtu}`,
  `joined {address, prefix, mtu}`, `players {players: [{name, address, path}]}` (path `host`,
  `direct`, `relay` or `unknown`), `status {dropped}`, `closed`, and `error {error}`.
- Errors: `not-installed`, `run-as-user`, `busy` (another room is open), `bad-code`,
  `wrong-code`, `full`, `connect`, `overlap`, `relay` (the relay didn't answer in 15 s),
  `bad-relay`, `no-subnet`, `lost`, and `iface: …` or `config: …` with the system's message.

**Dependencies:**

- `iroh` (MIT OR Apache-2.0);
- `tun-rs` (Apache-2.0);
- `tokio`, `serde`, `serde_json`, `libc`, `rand`.

A `cargo deny`-style license check is a test in `lan/tests/licenses.rs` that reads
`cargo metadata` and allows only GPL-3.0-compatible licenses.

**The iroh endpoint:**

- ALPN `bodega-lan/1`;
- `RelayMode::Custom` with the single configured URL;
- no discovery services: the ticket carries the creator's relay URL and direct addresses.

**Wire messages** (control on one bidirectional stream per member, JSON after a 4-byte
big-endian length, at most 64 KiB):

- member → creator: `{secret, name}`;
- creator → member: `{type: "welcome", address, prefix, mtu, players}`, then
  `{type: "players", players}` on every change.
- Refusals and ends are QUIC close codes: 1 the room closed, 2 wrong code, 3 full, 4 the member
  left.

**Frames** go in QUIC datagrams: the frame bytes, nothing else. The connection identifies the
member.

**The MTU** is fixed at 1100 for every interface in the room, since one Ethernet segment needs
one MTU. Measured in T3 (2026-12-16): iroh's `max_datagram_size` is 1162 right after connecting,
both on 127.0.0.1 and through n0's relay, and 1288 once the path is probed. So a full frame,
1100 + 14, fits from the first packet; the test `the_mtu_fits_the_first_datagram` keeps it so,
and `the_mtu_fits_a_relayed_datagram` (ignored, run by hand) checks the relay. A frame that
doesn't fit is dropped and counted (LN5).

**The switch** is a `HashMap<Mac, MemberId>`, refreshed on each frame. Broadcast and unknown
unicast go to all but the sender.

## 2. Privileges in detail (LN2)

The helper is set-user-ID root. On start:

1. Clear the environment and set `PATH=/usr/bin:/bin:/usr/sbin:/sbin` (tun-rs runs `ifconfig`
   and `ip` by name). Refuse to continue if the real uid is 0 (`run-as-user`), or if the
   effective uid isn't (`not-installed`). Tests run rooms in-process, so CI never needs the
   helper as root.
2. Read the first command line (`open` or `join`, with name and code or relay) before creating
   anything.
3. Take the one-room lock (`busy` if held). Remove leftovers (`feth78NN` on the Mac, `bodegaN` TAP devices on Linux). Create the
   interface, and set its address and MTU once the room's subnet is known. On a capture host,
   open the capture socket.
   - The creator knows its subnet before forking.
   - A member learns it only after joining. So the child sends the parent one more line,
     `{address, prefix, mtu}`, over a pipe. The parent validates it (inside `10.78.0.0/16`, a
     /24, an MTU from 576 to 1500) and applies it. Nothing else crosses back.
4. Fork. The child closes what it doesn't need, `setgid(getgid())`, `setuid(getuid())`, and
   checks that `setuid(0)` fails. Then it runs the room.
5. The parent waits for the child, or a pipe line. On the child's exit it removes the interface
   and exits with the child's status.

## 3. Engine (Dart, `packages/engine/lib/lan.dart`)

- **`lanHelper(home)`:** the shipped path, found like `bodega-cli`, and the installed path per
  platform.
- **`lanInstalled()`:** the installed file is owned by root, has the set-user-ID bit, and its
  `--version` equals the shipped one's.
- **`lanInstallCommand()` / `lanUninstallCommand()`:** the exact argv:
  - Mac: `osascript -e 'do shell script "…" with administrator privileges'`, where the shell
    line is `install -o root -g wheel -m 4755 <shipped> <target>` with both paths quoted;
  - Linux: `pkexec install -D -o root -g root -m 4755 <shipped> <target>`;
  - Linux without `pkexec`: the `sudo` line, for the app to show.
- **`LanRoom`:** spawns the installed helper and parses its JSON lines into a
  `Stream<LanState>` (`players`, `code`, `address`, `iface`, `error`, `closed`). It writes the
  ports set (LN7) every 2 s while open. `leave()` closes its standard input.
- **The room state for launches:** while a room is open the engine writes
  `<home>/lan/room.json` with `{iface, address}`, and deletes it on leave or exit.
  - `lanEnv` reads it. That works across processes: the app's room, and a launch from the CLI.
  - A stale file, left by a crash, is detected by checking that the interface exists.
- **`lanEnv`:** as in the first direction, with `addresses` replaced by the room file:
  - Rosetta, switch on, room open → the variable and `LAN play: <iface>`;
  - switch on, no room → `LAN play: no room`;
  - otherwise nothing.
- **The ports set:** for the running bottles with `lanPlay` on that capture (Native on the Mac,
  all on Linux), the UDP ports from `bottlePorts`.
- **The CLI:** `bin/bodega.dart` gains `lan install|uninstall|open|join`.
- **Removed:** `VirtualLan`, `virtualLanOf`, and the ZeroTier and Tailscale ordering. Ports gets
  the room's address from the room file, and lists it first.

## 4. App

- **Domain:**
  - `LanRoomState` (freezed): `installed`, `phase` (none, opening, open, joining, joined,
    closed), `code`, `address`, `players` (name, address, path), `error`;
  - `LanRepository`: `status`, `install`, `uninstall`, `open(name)`, `join(code, name)`,
    `leave`, `watch()`.
- **Data:** `LanRepositoryImpl` over `engine.LanRoom`. It is the only place that imports the
  engine for this.
- **Bloc:** `LanBloc`, app-wide, created at start so the room lives while you move between pages.
- **Page:** `app/presentation/lan/lan_page.dart`, with a route `/lan` and a sidebar item. It uses
  the existing `SettingsGroup` and `SettingsRow` and the app's text styles.
- **The switch:** in `bottle_column.dart`, shown with `caps.lanPlay` (Mac and Linux), on both
  engines. Its note reads the `LanBloc` state.
- **Ports:** `LanAddress.network` becomes a `room` flag, shown "Bodega room".
- **Removed:** `lan_guide_dialog.dart` and the ZeroTier texts.

## 5. Packaging and CI

- `tool/package_macos.sh`: `cargo build --release --target aarch64-apple-darwin` in `lan/`, then
  copy the binary to `Contents/MacOS/bodega-lan` before the app's ad hoc signing (line 156).
- `tool/package_linux.sh`: `cargo build --release --target x86_64-unknown-linux-gnu`, beside
  `bodega-cli`.
- `release-macos.yml` and `release-linux.yml`: install the stable toolchain (`rustup`). Cache
  `~/.cargo` and `lan/target`.
- `test.yml`: a `lan` job with `cargo test` on `ubuntu-24.04` and `macos-15`.

## 6. The relay (user)

`lan/relay/README.md` covers:

- `iroh-relay` (same iroh version as the helper) on a small Linux server;
- a domain with TLS (iroh-relay's own ACME config);
- the ports its docs list for the iroh version used: 443 TCP, plus a UDP port for address
  discovery (its number is still to confirm, T13);
- a systemd unit.

The engine has `const lanRelay = 'https://relay.<domain>'`, which the user fills in, and a
setting to override it. Before it exists, development builds use n0's public relay, and the
release waits for it.

Check from Cuba before choosing a provider: a member on ETECSA joins a room through the relay.

## 7. Local checks

- `cargo test` covers the room over iroh between three in-process endpoints on 127.0.0.1, with
  `RelayMode::Disabled`, the in-memory `Iface`, the capture filter, and the parser.
- No agent runs the set-user-ID helper or creates interfaces. The steps that need root are the
  user's (T5, T14).
