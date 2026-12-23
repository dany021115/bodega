# What Bodega touches

This page lists every host Bodega contacts, every folder it looks in or writes to, how it treats
macOS's quarantine, and the versions inside each release. If one of these changes, this page
changes with it.

## Telemetry

None. Bodega has no analytics, no crash reports and no usage statistics: it sends nothing about
you, your computer or your games.

## Hosts

What Bodega contacts on its own:

| Host | What for | When |
|---|---|---|
| `api.github.com` | Bodega's latest release | Once per start in a release build, and when you click **Check now** in Settings |
| `api.github.com`, `github.com` | Mach9's latest release, and the `appcast.xml` it publishes with it (which macOS it needs) | At most once a day |
| `raw.githubusercontent.com` | The anti-cheat list ([AreWeAntiCheatYet](https://areweanticheatyet.com)'s, from highball-db at a pinned commit), kept after the first time | Once, the first time the catalog needs it |

What Bodega downloads only when you ask, each file checked by SHA-256 or GitHub's digest:

| Host | What for |
|---|---|
| `github.com` (release downloads) | A Bodega update; Mach9's DMG; Wine Mono; SDL2, DXMT and DXVK-macOS when they need reinstalling |
| `api.github.com` | The release of the Wine Mono version Mach9 names |
| `raw.githubusercontent.com` | The core fonts and `d3dcompiler_47`, from the copies winetricks uses, at a pinned commit |
| `download.microsoft.com`, `download.visualstudio.microsoft.com` | Windows runtimes: Visual C++, .NET Framework 4.8, D3DX9, D3DX10, D3DX11, XACT |
| `msedge.sf.dl.delivery.mp.microsoft.com` | Microsoft Edge WebView2 (Microsoft's Fixed Version runtime, one 439 MB cabinet) |
| `us.download.nvidia.com` | PhysX |
| Steam's, EA's, Ubisoft's, Battle.net's, Epic Games', GOG's and Rockstar's servers | Each launcher's installer, from its vendor |

Pages Bodega opens in your browser, and never fetches itself: Apple's Game Porting Toolkit page,
the Switch emulator's official download page, and GitHub pages (this README, release notes, the
report form, highball-db's entries).

## Your network

Bodega reads your network interfaces' names and addresses, on this computer only, to show them in
an app's Ports. It sends them nowhere.

**Rooms** (Play with friends) are the one part of Bodega that talks to other computers for you,
and only while a room is open:

- **The helper.** Rooms need `bodega-lan`, which Bodega ships and installs only when you click
  Install, after your system's own password prompt (Bodega never sees the password). It goes to
  `/Library/PrivilegedHelperTools/bodega-lan` on the Mac and `/usr/local/libexec/bodega/bodega-lan`
  on Linux, owned by root with the set-user-ID bit, and Play with friends removes it. It starts as
  root only to create the room's network interface (a `feth` pair on the Mac, a `bodegaN` TAP
  device on Linux) and, for the bottles whose **LAN games in the room** is on, to watch for their
  broadcasts to 255.255.255.255; then the room runs as your user. A root part stays only to add
  routes to the room's interface: 255.255.255.255 when a VPN is your default route, and the other
  players' addresses below. When the room ends it removes the interface, and its routes with it.
- **Who it talks to.** Bodega's relay (`bodega-relay.duckdns.org`), or the one named in
  `<data folder>/lan/relay`, or, when you join, the one in the room's code; and the room's players. The
  traffic is QUIC, encrypted end to end: the relay sees addresses and encrypted bytes only. No
  discovery service, no DNS publishing, nothing else.
- **What goes to the room.** Whatever your computer sends on the room's interface: the games that
  use it. From bottles with **LAN games in the room** on, also their broadcasts to
  255.255.255.255, copied into the room; the original still goes to your own network.
- **Your private addresses.** Some games tell the others to reach them at their computer's own
  addresses instead of the room's. So the helper tells the room's players your private IPv4
  addresses (your network's, a VPN's), as those games do, and routes theirs into the room. Only
  addresses your computer otherwise reaches by its default route: never your own network's, your
  router's, or one a VPN routes specially. Only those bottles' UDP goes to them, to the player who
  named them; anything else sent to them is dropped until the room ends.

## Windows

Bodega for Windows has only the rooms, to play LAN games with friends on Mac and Linux. What it
touches besides the network section above:

- **The installer** asks for administrator rights once. It puts Bodega in `C:\Program Files\Bodega`
  and, each time it runs, downloads OpenVPN's TAP-Windows driver 9.27.0 (`dist.win10.zip`) from
  OpenVPN's release on `github.com`, checks its size and SHA-256 against the ones pinned in the
  installer, and adds it to Windows' driver store with `pnputil`. Bodega never stores the driver.
  Uninstalling Bodega leaves the driver, which other VPNs may use.
- **The service.** `bodega-lan.exe --service`, the service "Bodega rooms" (`BodegaLan`), starts
  with Windows and runs as SYSTEM. It waits on the pipe `\\.\pipe\bodega-lan`, which only this
  computer's signed-in users can open, for one room at a time. For a room it creates the network
  adapter "Bodega room", passes the room's frames between the adapter and the room, sets the
  room's address on it, and adds and removes the other players' routes after the same checks as
  on the Mac and Linux. It takes nothing else from the room: no paths, commands or settings. When
  the room ends, it removes the adapter and its routes. The room itself runs as your user, with
  no administrator rights.
- **The adapter** gets the lowest metric and the Private network category. So while a room is
  open, any program's broadcast to 255.255.255.255 goes to the room instead of your own network.
  That is how games find each other in the room.
- **The firewall** gets one rule, "Bodega rooms", which lets `bodega-lan.exe` take incoming
  connections, so players can connect directly. Uninstalling Bodega removes it, and the service.
- **Folders.** Bodega keeps its own data in `%LOCALAPPDATA%\Bodega`. An update is downloaded to
  the temporary folder, checked like on the other systems, and run with `/SILENT`; it asks for
  administrator rights again.

## Folders

| Folder | What Bodega does there |
|---|---|
| `~/Library/Application Support/Bodega` on a Mac; `~/.local/share/bodega`, or `$XDG_DATA_HOME/bodega`, on Linux | Its own data: bottles, engines, backends, downloads and cache |
| The system's temporary folder | A downloaded update, until it is installed; its sums file and signature, until they are checked |
| The folder `Bodega.app`, or the AppImage, is in | An update replaces it there, after Bodega closes |
| `/opt/bodega` | The package manager replaces it when a `.deb` or Arch package update runs after the system's password prompt |
| `/Applications` and `~/Applications` | Looks for `Mach9.app` and for the Switch emulator's app, and reads their `Info.plist` |
| `~/Downloads` and its direct subfolders, on a Mac | Lists file names to find one called `prod.keys`, and never opens it. Only while the Switch page is open and the keys are missing, every 3 seconds. macOS asks you once to allow it. |
| The Switch emulator's data folder: its `portable` folder if it has one, otherwise `~/Library/Application Support/Ryujinx` | Checks that the keys and the firmware are there. Copies the keys you choose, as they are, into its `system` folder. A file of the same name already there is first renamed, as it is, to `<name>.<yyyyMMdd-HHmmss>.bak` beside it. |
| `~/.switch/prod.keys` | Checks that it exists |
| Whatever you pick | Installers, programs, game folders, D3DMetal, Mach9, keys and firmware: read when you pick them. Of a Mac app made with nxnative, Bodega reads only its title id, the name of its executable, and its quarantine attribute. |

Window size, language and similar preferences go where the system keeps each app's preferences.

## Signing and quarantine on the Mac

- `Bodega.app` is signed ad hoc, with no Apple Developer ID, and is not notarized. That is why
  macOS asks you to click **Open Anyway** the first time.
- The first time it starts, Bodega copies the engine and backends it ships into its data folder,
  and removes the quarantine attribute from that copy only.
- Bodega copies Mach9 into its data folder with `ditto --noqtn`: the copy has no quarantine
  attribute, and your `Mach9.app` or the DMG keeps its own. Bodega never re-signs or edits Mach9 or
  D3DMetal.
- Bodega never removes an emulator's quarantine.
- The files Bodega downloads get no quarantine attribute, so Gatekeeper does not check them. The
  checks are their SHA-256 or GitHub's digest and, for Mach9, Apple's signature for Mach9's
  developer.
- An update's SHA-256 comes from the `SHA256SUMS-macos` file of the same GitHub release, and that
  file must be signed with Bodega's release key: `SHA256SUMS-macos.sig`, an ECDSA P-256 signature
  that the release workflow makes and the app checks with the public key it carries
  (`packaging/release-key.pub`), using `/usr/bin/openssl`, part of macOS. On Linux the AppImage,
  `.deb` and Arch packages use `openssl` from the `PATH`; without it, the app does not install
  the update and shows its release page. A release with no signature, or one that does not check,
  is not installed from the app. The `.deb` and Arch packages ask for administrator permission
  with `pkexec` and run `apt-get` or `pacman`; without `pkexec`, the app shows the package-manager
  command instead. Both files are downloaded to a temporary folder that is deleted after the
  check. The DMG is mounted read-only, its app is copied next to the running one, and a small
  script swaps them once Bodega has closed. A Linux package update opens the installed app again
  once Bodega has closed.

## Versions inside a release

| Platform | Component | Version | Pinned in |
|---|---|---|---|
| Mac | Wine, built from CrossOver's LGPL source | 26.3.0 | `wine/inputs.json` |
| Mac | MoltenVK | 1.4.2 | `wine/inputs.json` |
| Mac | DXMT, Highball's fork | 20261017T231707Z-331c552 | `packages/engine/lib/platform_mac.dart` |
| Mac | DXVK-macOS, async | 1.10.3 | `packages/engine/lib/platform_mac.dart` |
| Mac | SDL2 | 2.30.12 | `packages/engine/lib/engine.dart` |
| Linux | Wine staging WoW64, Kron4ek's build | 11.21 | `packaging/linux/assets.json` |
| Linux | DXVK | 3.1.1 | `packaging/linux/assets.json` |
| Linux | vkd3d-proton | 3.1 | `packaging/linux/assets.json` |

Mach9 and Wine Mono are not inside: Bodega downloads Mach9's latest release (0.4.0 or later) and
the Wine Mono version Mach9 names.
