# windows-rooms: proposal

## Why

Rooms let Mac and Linux players play LAN games together over the internet, but most of their
friends are on Windows and can't join. Today a mixed group needs another tool, such as Radmin VPN,
Hamachi or ZeroTier. A Windows build of Bodega with only the rooms closes that gap. Nothing else
of Bodega is useful there: on Windows, games run by themselves.

## What

A Windows 10 and 11 build (x86_64, and ARM64 on Windows 11) of Bodega whose only feature is rooms: open a room, join one,
see the players, leave. It speaks the same protocol (`bodega-lan/1`), so Windows, Mac and Linux
players share rooms. Older Mac and Linux versions need no change.

The user's decisions of 2026-12-22:

- **Rooms only.** The Windows app also has the language, the theme and updates, and nothing
  about bottles, engines, the catalog or the Switch.
- **TAP-Windows6 (OpenVPN) as the room's adapter.** It is an Ethernet adapter, like the `feth`
  pair on the Mac and the TAP device on Linux, so the room stays one Ethernet segment.
  - Wintun was turned down: it only carries IP, and its license would need an exception to
    Bodega's GPL.
  - The driver is downloaded at install from OpenVPN's own release and checked against a pinned
    size and SHA-256, the way Bodega fetches the Windows runtimes. It is never stored in the repo
    or in Bodega's packages.
- **A Windows service, installed once.** The installer asks Windows for administrator rights
  once (UAC), as the Mac and Linux ask for the password once. After that, rooms open without
  asking.
  - The service runs as SYSTEM and handles only the adapter and the routes.
  - The room itself (iroh, the relay, the players) runs as the user, in a process the app
    starts, as the child does on Unix (LN2).
- **Unsigned at first.** Windows SmartScreen shows "Windows protected your PC", and the user
  clicks More info, then Run anyway. The website and the release notes say so.

## Impact

- `lan/`:
  - a Windows service mode and a room process that talks to it over a named pipe;
  - a frame codec shared by every system;
  - Windows routes and network list;
  - Unix code fenced with `cfg(unix)`.
- `packages/engine/lib/lan.dart` and `engine.dart`: the Windows paths, "installed", the data
  folder, and no ports.
- `apps/bodega`:
  - a `windows/` runner;
  - on Windows, a window with only the rooms page;
  - the page's not-installed state on Windows;
  - updates through the installer.
- New `packaging/windows/bodega.iss` (Inno Setup) and `.github/workflows/release-windows.yml`.
  `test.yml` runs the helper's tests on Windows too.
- Website: a Windows download. Docs: `docs/what-bodega-touches.md`, `README.md`, the project's
  `CLAUDE.md`.
- Version 1.24.0 (a new feature).

**Limits, said in the docs:**

- While a room is open on Windows, every program's limited broadcasts (255.255.255.255) go to
  the room, not only the game's, as with Radmin VPN or Hamachi.
- With no bottles, LN13's "only the game's UDP" becomes "any program's UDP" to a player's
  announced address.
- One room per computer.
- Network access is needed to install, for the driver.

**The user's checks** need a Windows PC: install, open and join with a Mac or Linux player, and a
real LAN game. Whose PC is still to be decided.
