# windows-rooms: exploration

## The problem

Rooms ("Play with friends", `.sdd/archive/2026-12-18-lan-play/`) work on the Mac and on Linux.
Most of the players' friends are on Windows, and today they can't join a Bodega room, so a mixed
group still needs another tool (Radmin VPN, Hamachi, ZeroTier).

The goal: a Windows build of Bodega that has **only the rooms**. The rest of Bodega is Wine, and on
Windows games run by themselves, so none of it is needed there. That covers bottles, engines,
graphics backends, D3DMetal, Mach9, the catalog's fixes, the Windows runtimes and the Switch.

A Windows player must be able to:

- open a room and have Mac and Linux players join it;
- join a room a Mac or Linux player opened.

In both cases the game sees the room as an ordinary local network. The wire protocol stays the
same (ALPN `bodega-lan/1`), so older Mac and Linux versions meet Windows players with no change.

## What exists, and what is tied to Unix

### The helper (`lan/`, Rust, 3077 lines)

Portable as it is (pure logic over iroh and the `Iface` trait):

- `room.rs`: the protocol, LN4 and LN5;
- `switch.rs`: the switch;
- `cmd.rs`: the JSON lines;
- `iface.rs`: the `Iface` trait and the in-memory pair;
- `alias.rs`: the translation and which aliases to route, all but `own()`'s address read.

`cargo test`'s room tests run in-process with no interface, so they can run on a Windows CI
runner.

Unix-only, so it needs a Windows counterpart or must be skipped there:

- `lan/src/helper.rs:73-131` `setup()`:
  - clears the environment and sets a Unix `PATH`;
  - checks `getuid`/`geteuid` (set-user-ID root);
  - makes a `pipe` and `fork`s.
- `lan/src/helper.rs:151-206` `parent()`: the root side, with `signal`, `waitpid`, the address
  line and the alias routes.
- `lan/src/helper.rs:264-278` `drop_privileges()`: `setgroups`, `setgid`, `setuid`.
- `lan/src/platform.rs`:
  - `:20-38` `lock()`: `flock` on `/var/run` or `/run`;
  - `:40-201` the Mac module: `feth` pairs, the routing socket, `route`;
  - `:203-350` the Linux module: TAP `bodegaN`, `ip route`.
- `lan/src/capture.rs:172` (BPF) and `:272` (`AF_PACKET`): the broadcast capture, LN7.
- `lan/src/subnet.rs:22-53` `local_interfaces()`: `libc::getifaddrs`. `tun-rs` already pulls in
  the `getifaddrs` crate on Windows.
- `lan/src/main.rs:17-22`: `--version`, then `helper::run()`.

### `tun-rs` 2.8.21 on Windows (its README, in the cargo registry)

| | Wintun | tap-windows6 (OpenVPN) |
|---|---|---|
| Layer | L3 only: IP packets, no Ethernet header and no ARP | L2 (`Layer::L2`), as the Mac and Linux code uses today |
| Install | `wintun-embed` puts the official DLL (0.14.1) inside the exe; the driver installs itself on the first adapter, as administrator | A separate driver package, installed beforehand as administrator; `tun-rs` then creates the adapter (`component_id` `tap0901`) |
| Signed by | WireGuard LLC | OpenVPN Inc. |
| License | "Prebuilt Binaries License": a proprietary binary that may be redistributed only alongside software that uses it through `wintun.h`'s API, unmodified | GPL-2.0, a separate driver reached through `DeviceIoControl` |
| Our code | An L2⇄L3 shim: wrap outgoing IP packets in Ethernet frames with our MAC, answer ARP for our address, strip incoming frames | The existing L2 path |

- **Wintun and the GPL.** The helper is GPL-3.0-or-later. Loading Wintun in its process needs an
  additional permission under GPL-3.0 §7, which Bodega's authors would have to grant.
- **Wintun and the license test.** `lan/tests/licenses.rs` reads only crates' declared licenses.
  It would not see the DLL that `tun-rs` (Apache-2.0) vendors.

### Engine (`packages/engine`)

- `lib/platform.dart:88-92` `HostPlatform.detect()` throws `NotAvailable` for anything but macOS
  and Linux.
  - `lib/engine.dart:41-56` `bodegaHome()` calls `hostPlatform.defaultHome`, so any data folder
    on Windows throws today.
- `lib/lan.dart`:
  - `:24-26` `lanInstalledPath`: Mac or Linux only.
  - `:31-32` `lanShippedPath`: `bodega-lan` with no `.exe`.
  - `:48-63` `lanInstalled()`: the set-user-ID bit, plus `stat` for the owner.
  - `:71-135` the install and uninstall commands: `osascript`, `pkexec`, `install -m 4755`.
  - `:302-330` `lanPorts()`: reads the bottles.
  - `:384-395` `LanRoom._start`: `Process.start` of the installed helper, talking over its
    standard input and output.
  - `:470-555` the CLI: uses `USER` and `SIGINT`.
- The engine tests and `dart analyze` run on Linux in CI and would stay there.

### App (`apps/bodega`)

- There is no `windows/` runner. `flutter create --platforms=windows` makes one.
- Every plugin in `pubspec.yaml` lists a Windows implementation; to confirm with a real build.
  The plugins are `shared_preferences`, `url_launcher`, `file_selector`, `package_info_plus` and
  `desktop_drop`.
- `lib/main.dart:30-80` creates every bloc at start. Some touch the engine right away:
  - `SetupBloc` runs its check;
  - `BackendsBloc` checks Mach9;
  - and so on.
- `lib/app/router.dart:66-150`:
  - splash goes to setup, then to the library;
  - the rooms page is the `/lan` section (`:146`).
- `lib/app/shared/widgets/side_bar.dart:153-158`: the rooms item, shown with `caps.lanPlay`.
- `lib/app/shared/widgets/shell_body.dart:37`: the `bodega/menu` channel, from the macOS menu
  bar.
- `lib/data/repository/lan_repository_impl.dart` (109 lines): the only place that imports the
  engine for rooms. It is the layer rule's single entry point.
- `lib/data/repository/update_repository_impl.dart:105-111`: the update's installer and
  `SHA256SUMS-<os>` per OS. Only `macos` and `linux` exist.
- `lib/app/presentation/lan/lan_page.dart` (340 lines) and `LanBloc`: they can stay as they are,
  apart from the Linux-only `pkexec` and `sudo` text.

### Packaging, CI and website

- `.github/workflows/test.yml:27-40`: the `lan` job runs `cargo test` on `ubuntu-24.04` and
  `macos-15`, but not on Windows.
- `release-linux.yml` and `release-macos.yml`, each dispatched by hand with `--ref vX.Y.Z`:
  - build and package;
  - sign `SHA256SUMS-<os>` with `RELEASE_SIGNING_KEY`;
  - attest;
  - upload to the release and to the `bodega-releases` mirror.

  There is no `release-windows.yml`.
- Flutter can't cross-compile a Windows app. It builds only on Windows, so on a `windows-*`
  GitHub runner.
- `site/index.html:146-163` offers only the Mac and Linux downloads. Its texts are in
  `site/es.json`, and `tool/site_test.mjs` checks the links.
- Text that says Bodega is for Mac and Linux, which would change:
  - `docs/what-bodega-touches.md` (what the helper creates and where);
  - `README.md`;
  - the project's `CLAUDE.md`.

## What Windows changes about the design

1. **The privileges (LN1, LN2).** Windows has neither set-user-ID nor `fork`. Options:
   - a **UAC prompt for every room**. It is the simplest, a single "Yes" for an administrator,
     but it is not "once". An elevated process can't use its parent's standard input and output,
     so the JSON lines would go over a named pipe. The room, iroh included, would run as
     administrator unless the helper drops to the user, which on Windows means a second process
     with the user's token.
   - a **Windows service installed once**, with one UAC prompt, like today's "password once". It
     runs as SYSTEM and serves a named pipe that only the installing user may open.
     - It is the closest to LN1.
     - The room should not run as SYSTEM, so the service would start the room as the user and
       pass frames to it, since only an administrator can open the adapter's session.
     - It is the biggest piece of new code.
   - a scheduled task with the highest privileges, created once. It is a weaker version of the
     service, with no standard input and output either.
2. **Which broadcasts reach the room (LN7, LN8).** There are no bottles on Windows, so there is
   no switch, no ports set and no capture.
   - Windows sends a 255.255.255.255 broadcast from an unbound socket out of the interface with
     the lowest metric. Radmin VPN and Hamachi lower their adapter's metric for this.
   - So while a room is open, the room's adapter would get the lowest metric. Every program's
     limited broadcasts then go to the room, not only the game's: that has to be said in the docs.
   - Subnet broadcasts to `10.78.N.255` reach the adapter anyway.
3. **The firewall.** Windows labels a new adapter "Unidentified network", which uses the Public
   profile.
   - When a game first listens, Windows Defender Firewall asks the user, and its default allows
     only Private networks. So a game's inbound traffic from the room would be blocked.
   - The room's adapter needs the Private category.
   - The helper needs an inbound rule for its own UDP (iroh).
4. **The addresses a game names (LN13).**
   - Routes go through `route.exe` or the IP Helper API (`CreateIpForwardEntry2`).
   - Without bottles, the filter "only the bottles' UDP reaches an alias" needs a new rule.
     Options: any program's UDP, or LN13 later on Windows.
5. **Signing.**
   - Without an Authenticode certificate, SmartScreen shows "Windows protected your PC" (More
     info, Run anyway), and some antivirus programs may flag a program that makes a network
     adapter.
   - The drivers are already signed by their vendors, so they load either way.
   - A certificate costs money every year and needs identity checks; from Cuba that is likely
     hard.
6. **Updates (A1, A2).**
   - A running `.exe` can't replace itself. An installer (Inno Setup, or MSI) closes the app,
     replaces it and starts it again.
   - `SHA256SUMS-windows` and its `.sig` reuse the current signing.
   - Whether the GitHub Windows image ships Inno Setup is still to check.

## Project constraints

- Everything in git in English; the user is spoken to in Spanish.
- The layers: only `data/` imports `package:engine`; `tool/check_layers.sh`.
- The `.sdd` spec is the source of truth. LN1, LN2, LN3, LN7, LN8, LN12 and LN13 of
  `.sdd/archive/2026-12-18-lan-play/specs/lan-play.md` gain a Windows part. That part goes in this
  change's spec, which names the requirements it amends.
- Agents never run the helper with privileges, nor create network interfaces. There is also no
  Windows computer here, so:
  - the Windows app builds and `cargo test` run only on a CI runner;
  - every check with a real adapter, firewall or game is the user's.
- "Check against the real thing": two facts must be measured on a real Windows PC before the
  design settles.
  - Does Windows send 255.255.255.255 into a Wintun adapter at all? Wintun is a point-to-point IP
    adapter.
  - Does the lowest metric really make a game's broadcast take the room?
- No `git commit` or `git push` without the user's approval. The version bump is a minor one
  (1.24.0), through `tool/version.sh`. No tags by hand. No `pubspec.lock` changes in commits.
- Windows 10 and 11 on x86_64 only, as the Linux build is x86_64 only.

## Open questions for the user

1. **A Windows PC for the checks.** Whose? Nothing on Windows can be confirmed without one, from
   the adapter to a real match with a Mac.
2. **Signing.** Ship unsigned at first, with a note about SmartScreen's "Run anyway"? Or does
   someone on the team get a certificate?
3. **Wintun or TAP.** Wintun needs Bodega's authors to grant a GPL-3.0 §7 permission to use it.
   TAP needs a separate driver install. Are the authors (the team) willing to grant that
   permission?
4. **The Windows app's scope.** Only rooms, plus language, theme and updates? Or also a simple list
   of the user's games to open them? The recommendation is only rooms.
5. **Privileges.** One UAC "Yes" per room (simple), or a service installed once (like today)?
