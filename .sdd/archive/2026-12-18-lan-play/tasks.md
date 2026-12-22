# lan-play: tasks

Worktree `../lan-play`, branch `feat/lan-play`, from `origin/main` (`8c97738`).

Done in the first direction (ZeroTier) and kept:

- patch 0031, measured;
- `BottleSettings.lanPlay`;
- the switch;
- `lanEnv`;
- Ports naming;
- version 1.22.0.

Each task below says what it reworks.

## M1 The helper (agent, then user)

- [x] T0 Worktree and the sdd.
- [x] T1 `lan/`:
  - the `bodega-lan` crate, GPL-3.0-or-later, with iroh, tun-rs, tokio, serde and libc;
  - `--version`;
  - the JSON-lines parser (LN2), with tests;
  - the license test (`lan/tests/licenses.rs`).
- [x] T2 `room.rs` over the `Iface` trait, with the in-memory `Iface`. Open, join, the secret,
  the 8-player cap, leaving, closing, the switch and the oversize drop. Tests with three
  in-process endpoints on 127.0.0.1 and no relay (LN4, LN5).
- [x] T3 The interfaces:
  - feth through tun-rs on the Mac, and TAP on Linux;
  - leftover removal, the subnet choice and the MTU from `max_datagram_size` (LN3);
  - the privilege split and the pipe line (LN2).

  Unit tests where no root is needed. The agent also reports iroh's `max_datagram_size` on
  127.0.0.1 and over n0's relay.
- [x] T4 `capture.rs`: BPF and `AF_PACKET` sockets, the filter, the rewrite and its checksums,
  and the ports set read from standard input. Tests for the filter and the rewrite (LN7).
- [ ] T5 USER, spike on two computers (Mac and Mac, or Mac and Linux), with the helper installed
  by hand (`sudo install -o root -m 4755 …`):
  - open and join: `ping` across;
  - the Go probe's broadcast to `10.78.N.255` arrives;
  - direct or relayed, from Starlink and from ETECSA;
  - the MTU and the leftover cleanup.

  The results go in `exploration.md`. If `feth` or the datagram size fails, stop and change the
  spec.

## M2 Engine and CLI (agent)

- [x] T6 `lan.dart`:
  - install and uninstall commands, and `lanInstalled` (LN1);
  - `LanRoom` and its states;
  - `room.json`;
  - the ports set every 2 s.

  Tests with a fake helper script that prints JSON lines.
- [x] T7 Rework `lanEnv` to read `room.json` (`LAN play: no room`). Capability `lanPlay` true on
  Linux. Remove `VirtualLan` and `virtualLanOf`, and order Ports by the room. Update the LN3
  and LN1 tests to LN7 and LN10.
- [x] T8 The CLI: `bodega lan install|uninstall|open|join` (LN11), with parsing tests.

## M3 App (agent)

- [x] T9 Domain, data and bloc: `LanRoomState`, `LanRepository`, `LanRepositoryImpl` and
  `LanBloc` (app-wide), with bloc tests.
- [x] T10 The page "Play with friends": route, sidebar item, every state and error (LN9), ARB
  texts in English and Spanish, and widget tests.
- [x] T11 The switch:
  - shown on both engines and on Linux;
  - its two notes;
  - the ZeroTier guide and its texts removed;
  - Ports' "Bodega room" (LN8, LN10);
  - `.sdd/app-ports/spec.md`;
  - tests updated.

## M4 Ship (agent, then user)

- [x] T12 Packaging and CI:
  - `package_macos.sh` and `package_linux.sh` build and ship the helper;
  - `release-macos.yml`, `release-linux.yml` and `test.yml` (§5).

  Checked by running both package scripts locally (Linux in its container, if available) and
  finding the helper in the outputs.

  Done 2026-12-16, checked in part: `bash -n` on both scripts, `cargo build --release --locked
  --target aarch64-apple-darwin`, `tool/lan_licenses.py` for both targets (the crates' license
  notices, shipped beside the helper), and the three workflows parse as YAML. Not run: the full
  package scripts (no current engine tarballs here, no Docker daemon) and the Linux build, which
  the `lan` job of `test.yml` and `release-linux` run on ubuntu-24.04.
- [x] T13 `lan/relay/README.md`, the `lanRelay` constant and its setting, and
  `docs/what-bodega-touches.md`.
- [ ] T14 USER, after 1.22.0, which ships with n0's public relay (the user's decision of
  2026-12-17, LN6):
  - rent the relay's server and its domain, and run `iroh-relay` from the README;
  - a member on ETECSA joins through it;
  - fill in `lanRelay`.
- [x] T15 Checks:
  - `cargo test`, `flutter analyze`, `flutter test` and `tool/check_layers.sh`;
  - the engine's `dart analyze` and `dart test`;
  - `tool/version.sh check`;
  - `pubspec.lock` restored.

  2026-12-16: `cargo test --locked` 23 passed (1 ignored, run by hand: the relayed MTU);
  `flutter analyze` no issues; `flutter test` +1445 ~8 all passed; `tool/check_layers.sh` Layers
  OK; engine `dart analyze` no issues and `dart test` +753 ~5 all passed; `tool/version.sh check`
  OK 1.22.0.
- [x] T18 A VPN as the default route (LN7), found in the first real test on 2026-12-16:
  - the helper checks whether the default route's interface has `IFF_BROADCAST`;
  - if not, it skips the capture and routes 255.255.255.255 to the room's interface;
  - `Guarded` filters what reaches the room;
  - helper 0.1.1, so the app installs it again. The first real run showed `route -n add -host`
    refused with `EINVAL` (`route -n monitor`); 0.1.2 writes configd's form of the route through
    the routing socket instead.

  Checked: `cargo test`, and clippy for both targets. The route needs root: the user checks it
  with the VPN on, with `netstat -rn -f inet | grep 255.255.255.255` showing the room's interface
  and Blur's match seen from the other computer.
  - 2026-12-16 (Linux, Mullvad): Mullvad keeps `wlan0` as the main table's default and routes
    through its own table by `ip rule`, so `/proc/net/route` still looked like a broadcast
    interface and the helper captured on `wlan0` without routing broadcasts to the room. Helper
    0.1.3 asks the kernel (`ip -4 route get 255.255.255.255`), sees `wg0-mullvad` (no
    `IFF_BROADCAST`), skips the capture and routes 255.255.255.255 to the room's interface.
- [x] T19 The room never got the bottles' ports (LN7), found with Blur on 2026-12-16:
  - the app made the `Isolate.run` closure in the repository, so it also held the open room's
    `Process`;
  - every 2 s the message failed ("object is unsendable") and the engine stayed quiet, so the
    helper held back every limited broadcast;
  - `lanPortsInBackground` is now top-level in the engine;
  - checked: the search reached the Linux member.
- [x] T20 The addresses a game names (LN13), found the same night: Blur's host named its Wi-Fi's,
  a bridge's and Mullvad's addresses, not the room's.
  - `alias.rs`, the parent's checked routes, and helper 0.2.0.
  - Checked: `cargo test`, and clippy for both targets.
  - The routes need root: the user checks a join with the VPNs on.
- [ ] T16 USER: a real match with friends from the debug app, on Rosetta, Mach9 and Linux. Then
  approve the commit, push and PR.
  - Blur matches on Mach9 and on Linux, on 2026-12-16 and 2026-12-17.
  - On 2026-12-17 the user chose to release 1.22.0 before the rest. Still open (`verify.md`):
    - LN13 with a VPN host;
    - a Rosetta bottle, with the engine T17 builds;
    - a member on ETECSA.
- [x] T17 After the merge, with the user's go: the release notes, `release-macos` with
  `build_engine` (patch 0031), and `release-linux`.
  - v1.22.0 is out for Linux since 2026-12-17 and for the Mac since 2026-12-18.
  - The first `release-macos` run was cancelled: Homebrew no longer has Intel bottles, so its
    "toolchain" step was compiling LLVM after four hours. `build.yml` now pins homebrew-core
    (branch `ci/pin-homebrew`).
  - The engine was built from that branch, whose `wine/` is v1.22.0's:
    `engine-wine-11.0-20261218T030926Z-release`, with all 30 patches, 0031 included. `release-macos`
    then packaged it from the tag.

Archived on 2026-12-18 with T5, T14 and T16 open: they are the user's, and `verify.md` lists what
is left of them.
