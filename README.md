# Bodega

Website: https://dany021115.github.io/bodega/

Bodega lets you play Windows games on a Mac with Apple silicon (M1 or later) or on an x86_64 Linux
PC, and Nintendo Switch games on the Mac through an emulator you install. It is free and open
source.

Under the hood, it runs games with Wine and picks a graphics backend for each one. On the Mac, each
bottle runs on one of two engines: Bodega's own x86_64 Wine under Rosetta 2, with Wine's wined3d,
DXMT, DXVK, or Apple's D3DMetal once you import it; or the Native engine,
[Mach9](https://github.com/athei/mach9), an arm64 Wine that runs games without Rosetta, with mtld3d
for Direct3D 9, DXMT for Direct3D 10 and 11, and vkd3d-proton for Direct3D 12. On Linux, Bodega
ships Kron4ek's Wine 11.21 staging, with DXVK for Direct3D 8 to 11 and vkd3d-proton for Direct3D 12.

It is young and moves fast, so expect rough edges. Each game's page shows what is known about it;
there are no fps or battery measurements yet.

## Start here

On a Mac:

1. **Check your macOS.** Apple menu → About This Mac. You need macOS 14 or later, and 26.4 or later
   for the Native engine.
2. **Install.** Download `Bodega-<version>-macos-arm64.dmg` from the
   [Releases page](https://github.com/dany021115/bodega/releases/latest), open it, and drag Bodega
   to Applications.
3. **Open it the first time.** macOS blocks it, because Bodega is signed without an Apple Developer
   ID and isn't notarized: Apple hasn't reviewed it. If you trust it, open System Settings →
   Privacy & Security and click **Open Anyway**. [What Bodega touches](#what-bodega-touches) lists
   what it does on your Mac.
4. **Rosetta.** If your Mac doesn't have Rosetta 2 yet, Bodega's first screen says so and gives you
   a command to copy into Terminal.
5. **Make a bottle.** A bottle is a mini Windows for your games, with its own settings. Click
   **New bottle**, give it a name, and create it. The first one takes a few minutes.
6. **Add a launcher.** In the bottle, click **Add app**, open **Popular**, and pick Steam, EA app,
   Ubisoft Connect, Battle.net, Epic Games Launcher, GOG Galaxy or Rockstar Games Launcher. Bodega
   downloads its installer from the vendor's own server and runs it: finish it in its window.
7. **Play.** Start the launcher from the Library and install your games in it, as on Windows.

On Linux, see [Install](#install), then follow the same steps from step 5.

## What it does

- **Bottles.** Each bottle is its own Windows prefix with its own settings: engine, graphics
  backend, sync mode, the Windows user name games see, and options per program.
- **Native engine on the Mac.** Install Mach9 from Settings and new bottles run natively on Apple
  silicon: Windows code runs through FEX instead of Rosetta, and games can use much less CPU.
  Bodega copies Mach9 unmodified after checking its signature, and puts Wine Mono into each Mach9
  bottle. Your existing bottles stay on the Rosetta engine until you move them. A program built
  for Windows on ARM runs there with no translation at all; the app marks it ARM64, and on the
  Rosetta engine Bodega says why it cannot run it (`bodega probe <path>` tells a program's
  architecture from the terminal).
- **Graphics backends.** Bodega reads each `.exe` to tell 32 from 64 bits and which DirectX it uses,
  picks a backend that fits, and warns you when the one you chose doesn't.
- **Catalog and fixes.** Known games and launchers come with tested settings, and per-game fixes come
  from [highball-db](https://github.com/gauthierpiarrette/highball-db) (CC0). The
  [list of games](docs/games.md) shows each one's rating and status, as the app does.
- **Anti-cheat status.** Each catalog entry shows its anti-cheat status from
  [AreWeAntiCheatYet](https://areweanticheatyet.com) before you install. Bodega never tries to get
  around anti-cheat.
- **Nintendo Switch games on the Mac.** Bodega works with Ryubing, an emulator you install yourself;
  if it is missing, Bodega links to Ryubing's official download page. You bring your own keys,
  firmware and games, from your own console. Bodega copies the keys as they are into the `system`
  folder of Ryubing's data folder, first renaming a file of the same name there to a dated `.bak`
  beside it, and hands the firmware to Ryubing's own installer. While the Switch page is open and the keys are missing, Bodega looks in
  Downloads, and in the folders right inside it, for a file named `prod.keys`, without opening it,
  and offers its folder: nothing is copied until you click. Bodega launches the games with Ryubing, and also opens
  Switch games you made into Mac apps with nxnative.
- **Android games on the Mac (first version).** An optional download puts a whole Android inside
  Bodega's window, on macOS 15 or later: install APK files, or add Google Play and sign in yourself.
  Each game has keys, mouse and controller controls you can place over the picture. Android runs in
  a virtual machine and does not hide it, so games that refuse emulators will not start.
- **Play with friends.** LAN games with friends on other networks, on the Mac, on Linux and on
  Windows (where Bodega has only the rooms): one
  of you opens a room and sends its code, and up to 8 players join it, as if on one network.
  Bodega installs a small helper once, after your system's own password prompt, to make the
  room's network card. Turn on **LAN games in the room** in a bottle so the game's search for
  matches reaches the room. The traffic is encrypted end to end; see
  [What Bodega touches](docs/what-bodega-touches.md#your-network).
- **Gamepads** through SDL2.
- **Updates.** A release build looks for a new release once per start, or when you click **Check
  now** in Settings, and asks before installing it. On macOS, and with the Linux AppImage, it then
  checks that the release's sums file is signed with Bodega's own release key, downloads the
  release, and checks its SHA-256 against that file: so the update proves both that it is intact
  and that it was built by Bodega's release workflow. A release without that signature is not
  installed from the app. On Linux the check needs `openssl`. The `.deb` and Arch packages show
  the command to run instead. Your bottles and settings stay.
- **A command-line tool**, `bodega`, built on the same engine as the app.

## Which engine for which game

On the Rosetta engine, Bodega reads each game's `.exe` and picks a backend for it; on the Native
engine, Mach9 picks one itself. Either way, you can pick another one in the game's options, and
Bodega warns you when your choice doesn't fit.

| The game uses | Rosetta engine | Native engine (Mach9) |
|---|---|---|
| Direct3D 9 | wined3d, or DXVK's d3d9 (`dxvk9`) if you pick it | mtld3d |
| Direct3D 10 or 11 | DXMT, or DXVK when DXMT is missing | DXMT |
| Direct3D 12 | D3DMetal, once you import it, for 64-bit games; otherwise Wine's own | vkd3d-proton |
| Direct3D 8 | wined3d | wined3d, or mtld3d if you pick it (Mach9 0.7.0 or later) |
| Older DirectX, or none found | wined3d | Mach9's own choice |

A bottle can move to the other engine with its games, either way: open the bottle and click
**Move to the Native engine…** or **Move to the Rosetta engine…**. Its registry and the runtimes
it installed don't move: Bodega lists the runtimes to install again. Moving back to Rosetta, the
confirmation names any ARM64 app that needs the Native engine and won't run after the move.

## What Bodega touches

- **No telemetry.** Bodega sends nothing about you, your computer or your games.
- **On its own, it only asks GitHub:** once per start in a release build, for Bodega's latest
  release; at most once a day, for Mach9's latest release; and once, for the anti-cheat list,
  which it then keeps.
- **Everything else is a download you ask for,** from the source's own server, checked by SHA-256
  or digest: a launcher's installer from its vendor, a Windows runtime from Microsoft or NVIDIA,
  and Mach9 and Wine Mono from GitHub.
- **Your folders.** Bodega keeps its data in a folder of its own. It looks in Applications for
  Mach9 and for the Switch emulator, in Downloads only for the Switch keys (see above), and reads
  what you pick.

The full list, with every host, every folder and the versions inside each release, is in
[docs/what-bodega-touches.md](docs/what-bodega-touches.md).

## Requirements

On a Mac:

- Apple Silicon (M1 or later) with Rosetta 2. Rosetta is still needed for Bodega's own engine.
- macOS 14 Sonoma or later.
- For the Native engine (Mach9): macOS 26.4 or later on Apple silicon.

On Linux:

- x86_64, with Ubuntu 24.04 or later. Other distributions can use the `.tar.gz` or the
  AppImage, and Arch has its own package.
- Vulkan on a real GPU, and PulseAudio or PipeWire.

## Install

Download the latest release from the
[Releases page](https://github.com/dany021115/bodega/releases/latest).

**macOS.** Open `Bodega-<version>-macos-arm64.dmg` and drag Bodega to Applications. The app is not
notarized, so macOS blocks it the first time: open System Settings → Privacy & Security and click
**Open Anyway**.

**Linux.**

- `.deb`: `sudo apt install ./Bodega-<version>-linux-amd64.deb`
- AppImage: `chmod +x Bodega-<version>-linux-x86_64.AppImage`, then run it.
- `.tar.gz`: extract it and run `./bodega`.
- Arch: `sudo pacman -U Bodega-<version>-arch-x86_64.pkg.tar.zst`

**Windows 10 and 11** (on ARM, Windows 11). Only the rooms, to play LAN games with friends on Mac and Linux. Run
`Bodega-<version>-windows-setup.exe`; it asks for administrator rights once, for the rooms'
network driver and service. The installer isn't signed yet, so Windows may warn about an unknown
publisher: click **More info**, then **Run anyway**. See
[What Bodega touches](docs/what-bodega-touches.md#windows).

The Linux section of [apps/bodega/README.md](apps/bodega/README.md#linux) has the details: data
folders, gamepads, ntsync, HUD.

### Native engine (Mach9)

On a Mac with macOS 26.4 or later, open Settings ▸ Native engine (Mach9) and install it. Bodega
uses the `Mach9.app` in Applications when it is at least as new as the latest Mach9 release Bodega
knows of (offline, the last one it saw); otherwise it downloads that release's DMG from GitHub,
checked against GitHub's digest. You can also pick a `.dmg` or `.app` yourself. Either way, Bodega needs Mach9 0.4.0 or
later, checks Apple's signature for Mach9's developer, and keeps a new version only after a test
run passes. It also downloads the Wine Mono that Mach9 names, which .NET launchers need, from its
GitHub release. Mach9 is never bundled with Bodega. From the command line:
`bodega runtime install mach9`, then `bodega create --runtime mach9 <bottle>`.

### D3DMetal

D3DMetal is part of Apple's Game Porting Toolkit and has its own license, so Bodega never bundles or
downloads it. To use it, download the Game Porting Toolkit from Apple yourself and import it from
Bodega's Settings. Its license is between you and Apple. D3DMetal works only with the
Rosetta engine, not in Mach9 bottles.

## Build from source

You need Flutter 3.47 (Dart 3.13), and Xcode on a Mac. The rooms' helper needs Rust 1.88 or
later (`cd lan && cargo test`).

```
git clone https://github.com/dany021115/bodega.git
cd bodega/apps/bodega
dart run build_runner build --delete-conflicting-outputs
flutter run -d macos    # or: flutter run -d linux
```

The engine and the CLI:

```
cd packages/engine
dart test
dart compile exe bin/bodega.dart -o ../../build/bodega
```

The Wine engine is built by the `build-engine` workflow from the recipe in [wine/](wine/) (see
[wine/README.md](wine/README.md)). `tool/package_macos.sh` and `tool/package_linux.sh` package the
releases.

## Repository layout

| Path | What it holds |
|---|---|
| [apps/bodega](apps/bodega) | The Flutter app, for macOS and Linux, and its rooms-only build for Windows |
| [packages/engine](packages/engine) | The engine (pure Dart) and the `bodega` CLI |
| [android](android) | `Bodega Android.app`, the optional Android engine for the Mac (Swift), built on Avo |
| [wine](wine) | The recipe and patches that build Wine and its host libraries |
| [lan](lan) | `bodega-lan`, the rooms' helper (Rust), and how to run the relay |
| [packaging](packaging) | Packaging files for Linux (Debian, Arch, AppImage), macOS and Windows (Inno Setup) |
| [tool](tool) | Versioning and packaging scripts |
| [.sdd](.sdd) | Specs, written before the code; finished ones are in `.sdd/archive/` |

## Contributing

- Everything in git is in English: code, comments, docs, specs, commit messages, branch names and
  pull requests.
- Versions follow SemVer, and only the `tag-version` workflow creates tags: see
  [AGENTS.md](AGENTS.md).
- Bodega doesn't help bypass anti-cheat, and doesn't use code or data from CrossOver's closed parts.
  CrossOver's LGPL Wine source is fine.

## License

Bodega is free software under the GNU General Public License, version 3 or later: see
[LICENSE](LICENSE).

The Wine build recipe and its patches in [wine/](wine/) are under the GNU Lesser General Public
License, version 2.1 or later, like Wine itself: see [wine/LICENSE](wine/LICENSE).

Releases bundle third-party components under their own licenses, among them Wine, DXVK, DXMT,
MoltenVK, vkd3d and SDL2: see [wine/NOTICE.md](wine/NOTICE.md) and
[packaging/linux/LICENSES](packaging/linux/LICENSES).

The Android engine is downloaded, never bundled. It is built on Avo (Apache-2.0), whose virtual
machine is under the BSD 3-Clause License; Android's system image comes from Google's own server.

The Native engine is downloaded, never bundled, and never modified: Mach9 (Zlib, © 2026 Alexander
Theißen) with what it ships, among them mtld3d (Zlib), FEX (MIT), DXMT and vkd3d-proton, and Wine
Mono (MIT/MPL), downloaded from WineHQ. Each keeps its own license.

## Credits

- [Wine](https://www.winehq.org), and CodeWeavers for the LGPL Wine source of CrossOver that the
  macOS engine is built from.
- [Highball](https://github.com/gauthierpiarrette/highball), whose engine recipe and game data
  Bodega builds on.
- [Mach9](https://github.com/athei/mach9) by Alexander Theißen, the Native engine, with mtld3d
  and FEX.
- [Avo](https://github.com/nizwar/avo), which the Android engine is built on.
- DXVK, DXMT, MoltenVK, vkd3d-proton, Wine Mono, SDL and AreWeAntiCheatYet.

Bodega is not affiliated with Apple, CodeWeavers, Google or Nintendo. CrossOver is a trademark of
CodeWeavers, D3DMetal and Game Porting Toolkit belong to Apple, Android and Google Play are
trademarks of Google LLC, and Nintendo Switch is a trademark of Nintendo.
