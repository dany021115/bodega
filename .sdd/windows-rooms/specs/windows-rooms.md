# Spec: windows-rooms

Rooms on Windows. Each requirement names the lan-play requirement it amends for Windows
(`.sdd/archive/2026-12-18-lan-play/specs/lan-play.md`). What it doesn't change, such as the
protocol, the frames, the relay and the errors, holds on Windows as written there.

- **(agent):** an agent checks it, with tests, a build, or CI on a Windows runner.
- **(user):** it needs a Windows PC and a second computer, so the user checks it.

## WR1 What the Windows build is

- **Systems:** Windows 10 and 11 on x86_64, and Windows 11 on ARM64 (the user's decision of
  2026-12-23). Nothing older, and not Windows 10 on ARM, which can't run x64 programs.
  - On ARM64 the app is the x64 one, under Windows' emulation. The helper and the driver are
    ARM64.
- **A fresh Windows is enough:** no binary needs Visual C++'s runtime DLLs.
- **What it has:**
  - the rooms page (LN9);
  - the language and the theme;
  - updates (WR8).
- **What it doesn't have:** no bottles, engines, catalog, Switch or Ports, and no `bodega` CLI.
- **Its text** never mentions bottles, Wine, passwords or the terminal.
- **The engine** is used only for rooms. Nothing on Windows reaches `hostPlatform`, which stays
  Mac and Linux only.
- **The data folder** is `%LOCALAPPDATA%\Bodega`.

Scenarios:

- (agent) The Windows app builds on a Windows runner (`flutter build windows --release`).
- (agent) With the Windows flag, the app's router has only the rooms page, and no sidebar item
  leads elsewhere.
- (agent) `bodegaHome` on Windows gives `%LOCALAPPDATA%\Bodega`, made if missing, without
  touching `hostPlatform`.

## WR2 Installing (amends LN1 and LN11)

One installer, `Bodega-<version>-windows-setup.exe` (Inno Setup). It installs for every
user of the computer, in `Program Files\Bodega`, after one UAC prompt. It:

1. copies the app and the `bodega-lan.exe` for the processor, x64 or ARM64;
2. downloads TAP-Windows6's driver package, on every install and update (190 KB):
   - the file is `dist.win10.zip`, from OpenVPN's GitHub release `9.27.0`
     (`OpenVPN/tap-windows6`);
   - it is checked against the size and SHA-256 pinned in the installer's script, and the
     install stops with a plain message if it doesn't match or can't be downloaded;
   - the package has the x64 and the ARM64 driver, and the installer takes the processor's;
   - the driver is added to Windows' driver store with `pnputil /add-driver`, which keeps one
     copy; the service creates the adapter from there.
3. adds a firewall rule, "Bodega rooms", that lets `bodega-lan.exe` receive (iroh's UDP);
4. creates and starts the service `BodegaLan` (WR3): automatic start, restarted by Windows 5 s
   after a crash.

The other operations:

- **An update** runs the same installer. It stops the service before copying, and starts it
  after.
- **Uninstalling** stops and removes the service, the firewall rule and the files. It leaves
  the TAP driver, which OpenVPN may also use; the docs say how to remove it.
- **"Installed"** (LN1), on Windows, means the service `BodegaLan` exists. The app never installs
  or uninstalls the helper itself. If it is missing, the page offers to download Bodega again
  (WR7).
- **The installer's script** names only OpenVPN's release URL, with its size and SHA-256. The
  driver is never stored in the repo or in Bodega's packages.

Scenarios:

- (agent) The script's pinned size and SHA-256 equal the real file's, measured once when they
  are written down.
- (agent) The release build makes the installer, and installs it silently on an x64 and
  an ARM64 runner. Then:
  - `sc query BodegaLan` says running;
  - the firewall rule exists;
  - `bodega-lan.exe --version` prints the version, and the file is for that processor;
  - the driver is in the driver store;
  - a room opens through Bodega's relay, its adapter is as WR4 says, and the adapter goes when
    the room is left (the user's decision of 2026-12-23).
- (agent) The release build finds no binary that needs `vcruntime` or `msvcp` DLLs.
- (user) Installing on a Windows PC asks once (UAC), and rooms then open without asking.
  Uninstalling removes the service and the rule.

## WR3 The service and the room process (amends LN2)

**The service.** `bodega-lan.exe --service`, run by Windows as SYSTEM.

- It serves the named pipe `\\.\pipe\bodega-lan`:
  - only local clients, and only the interactive users, SYSTEM and administrators may connect;
  - one room at a time: while one is open, another connection gets `busy` and is closed.
- For a connection, it:
  1. creates the room's adapter (WR4) and answers with its name;
  2. passes Ethernet frames both ways between the adapter and the connection;
  3. applies the room's address and MTU once, from the connection's first config line, only if
     it is valid. Valid means: inside `10.78.0.0/16`, a /24, a host from 1 to 254, and an MTU
     from 576 to 1500, as LN2 has it. Then it sets WR4's metric and network category;
  4. adds and removes alias routes as the connection asks, with LN13's checks (WR6);
  5. when the connection ends, or the service stops, it removes the adapter, which takes its
     routes with it.
- It takes nothing else from the connection: no paths, no commands, and no environment.

**The room process.** `bodega-lan.exe` with no arguments, started by the app as the user.

- It reads and writes the same JSON lines as on Unix: the same commands, events and errors.
- It connects to the pipe first. If there is no pipe it reports `not-installed`, and `busy`
  if the service says so.
- It runs the room (iroh, the relay, the switch) with the pipe as its interface. It never has
  administrator rights.
- When its standard input ends (the app quit or left), it leaves, the pipe closes, and the
  service removes the adapter.

**The pipe's messages.** Each message is a 1-byte kind, a 2-byte big-endian length, and that
many bytes:

- kind 0: an Ethernet frame;
- kind 1: one JSON object, control.

A message longer than 1600 bytes, or with an unknown kind, ends the connection.

Scenarios:

- (agent) Unit tests, on every system:
  - the codec, both ways;
  - the size limit and an unknown kind end it.
- (agent) Unit tests of the service's handler, on every system, with a fake adapter and an
  in-memory connection:
  - frames pass both ways;
  - a bad config line is refused and changes nothing;
  - a good one sets the address, the MTU, the metric and the category;
  - the adapter goes when the connection ends, or when the service stops.
- (user) Opening a second room while one is open says another room is open (`busy`).
- (user) While in a room, Task Manager shows `bodega-lan.exe` twice: the room process as the user,
  and the service as SYSTEM.
- (user) Ending the room process in Task Manager, or quitting Bodega, removes the adapter within
  a second.

## WR4 The room's adapter (amends LN3)

- **The adapter:** a TAP-Windows6 adapter named "Bodega room".
  - A leftover adapter with that name, left by a crash, is reused, then removed when that room
    ends.
- **Address and MTU:** the room's address and the MTU 1100, as on the Mac and Linux.
  - On IPv4 only: Windows refuses an IPv6 MTU under 1280 (error 87, found on Windows 11 on ARM
    on 2026-12-23).
- **Metric 1,** so that Windows sends limited broadcasts out of it (WR5).
- **The network category Private,** so that the firewall's usual rules for games, which Windows
  allows on Private networks by default, apply to the room.
  - Windows refuses it while the network is still "Identifying...", which took over 45 s on
    GitHub's runners (2026-12-23): it is tried until it can be set, for up to 10 minutes.

Scenarios:

- (agent) The handler's fake adapter records the address, the MTU, metric 1 and Private, in that
  order, after a good config line.
- (user) `Get-NetIPInterface -InterfaceAlias "Bodega room"` shows metric 1 and NlMtu 1100.
  `Get-NetConnectionProfile` shows Private. `ipconfig` shows the room's address.

## WR5 Which broadcasts reach the room (amends LN7 and LN8)

- On Windows there is no switch (LN8), no ports set and no capture (LN7). The app sends the
  helper no ports.
- While a room is open, every program's 255.255.255.255 broadcast that Windows sends by its
  routes goes out the room's adapter, because it has the lowest metric (WR4).
- So does every send to the room's subnet broadcast address.
- The room's switch treats them as any other frame. Nothing is captured or copied.
- The docs say that, while a room is open, other programs' limited broadcasts reach the room
  too, as with Radmin VPN or Hamachi.

Scenarios:

- (user) With Wi-Fi up and a room open, the Go probe's broadcast to 255.255.255.255 on Windows
  reaches a Mac in the room. With the room closed, it goes to the Wi-Fi as before.

## WR6 The addresses a game names (amends LN13)

- **Each Windows player announces its private addresses** as LN13 says. They are read from
  Windows' adapters.
- **Routes.** The service routes another player's alias only with LN13's checks. "Reached only by
  a default route" is Windows' best route to the alias (`GetBestRoute2`) having a prefix of 0,
  or a VPN's 1. The command is `route ADD <alias> MASK 255.255.255.255 <player> IF <index>`. It
  removes only what it added, and the adapter's removal drops the rest.
- **Into the room:** any UDP from this computer to an alias goes to that player's room address.
  There are no bottles to tell the game's from the rest. TCP is still dropped.
- **The rest of LN13 holds:** the flows, the replies from the alias, the checksums, and its other
  limits.

Scenarios:

- (agent) Unit test: Windows' best-route answer counts as a default route only with a prefix of
  0 or 1.
- (agent) Unit test: with no ports filter, a UDP datagram from any port to an alias is
  translated, and TCP is dropped.
- (user) A game whose host names its Wi-Fi address (Blur), with a Windows player and a Mac:
  joining works both ways.

## WR7 The app on Windows (amends LN9)

- **The window:**
  - the rooms page;
  - a language menu and the theme;
  - the update notice when there is one.
- **The page** is LN9's, with these changes:
  - Not installed (the service is missing): one paragraph saying the rooms' service is missing
    and that installing Bodega again repairs it, with a "Download Bodega" button that opens
    the website's download section. There is no install button, password text or command.
  - It never mentions bottles or the LAN switch. Its intro says the game sees the room as a
    local network, and that the room must be open before the game starts.
- **Quitting** the app leaves the room, as LN9 has it.

Scenarios:

- (agent) Widget tests, in English and Spanish, with a fake repository: the Windows
  not-installed state shows its paragraph and button and no install button. The no-room,
  in-room and error states show no bottle text.

## WR8 Updates (amends the app-updates spec, A2 and A4)

- **The installer the app picks:** `Bodega-<version>-windows-setup.exe`, checked through
  `SHA256SUMS-windows` and its `.sig`, as on the other systems.
- **Installing it:** the app starts the installer with `/SILENT` and quits.
  - Windows asks for UAC.
  - The installer replaces the app, restarts the service, and opens Bodega again as the user.

Scenarios:

- (agent) The update repository's test: on `windows` it picks the setup `.exe` and
  `SHA256SUMS-windows`. Preparing it gives the installer with `/SILENT`.
- (user) From one Windows version to the next: one UAC prompt, and Bodega opens again on the new
  version.

## WR9 Repo, packaging and CI (amends LN12)

- **`lan/`:**
  - The Unix-only code is behind `cfg(unix)`, and the Windows code behind `cfg(windows)`.
  - `cargo test` runs on `windows-2025` and `windows-11-arm` too, in `test.yml`.
  - `tun-rs` is never built with `wintun-embed`; the license test checks it.
  - New dependencies are GPL-3.0-compatible, and the license test passes.
- **`release-windows.yml`,** dispatched by hand:
  - **Any ref:** it builds the app and the helper, makes the installer, installs it on the
    runner (WR2's check), and uploads it as the run's artifact. That is how a test build reaches
    the user's Windows PC.
  - **A version tag:** it also writes `SHA256SUMS-windows`, signs it with `RELEASE_SIGNING_KEY`,
    attests the installer, and uploads all three to the release and to `bodega-releases`.
- **`packaging/windows/bodega.iss`:** the installer's script.

Scenarios:

- (agent) `cargo test` passes on Linux, the Mac and Windows. So do `flutter analyze`,
  `flutter test`, `tool/check_layers.sh`, and the engine's `dart analyze` and `dart test`.
- (agent) `release-windows.yml` run on the branch produces the installer artifact, and its
  install check passes.

## WR10 Website and docs

- **The website's download section** gets Windows, "Windows 10 and 11: rooms only, to play with
  friends on Mac and Linux". It links the release's setup `.exe`, with the SmartScreen note.
  English and Spanish (`site/es.json`); `tool/site_test.mjs` passes.
- **`docs/what-bodega-touches.md`** gets a Windows section:
  - the service, which runs as SYSTEM, and what it does;
  - the driver, where it comes from and how it is checked;
  - the adapter, its metric and category;
  - the firewall rule;
  - the alias routes;
  - WR5's broadcast limit.
- **`README.md` and the project's `CLAUDE.md`** say there is a Windows build with only the rooms.
- **The archived lan-play spec** gets one line under its title pointing here for Windows.

Scenarios:

- (agent) `node --test tool/site_test.mjs` passes, with the Windows link.

## WR11 Version

1.24.0. `tool/version.sh check` passes.
