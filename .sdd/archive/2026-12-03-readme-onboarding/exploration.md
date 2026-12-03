# readme-onboarding: exploration

## Problem

A simulated launch panel (five personas, 2026-12-03) read the README and the 1.14.0 notes. Their shared blockers, which the README alone can fix:

1. Newcomers are lost from the first sentence: it opens with wined3d, DXMT, DXVK, D3DMetal, Mach9 and "Windows prefix". There is no plain "start here", no word on why macOS warns, and nothing on which macOS version you need or how to check it.
2. Trust: nobody can tell which hosts Bodega contacts, which folders it reads (Downloads, every 3 s, for the Switch keys), whether anything leaves the machine, or what the update check proves.
3. Nothing says which engine or backend suits which kind of game, or whether a bottle can move between engines.
4. Linux readers can't see what's under the hood: the Wine source, DXVK and vkd3d-proton versions, and whether DX12 works.
5. Switch readers ask where Bodega puts the keys in Ryubing's folder, and whether it replaces what is there.

The code also shows that **three sentences of the README are wrong today** (below). Those are fixes, not just additions.

## What the README says now vs. what the code does

| README | Code | Verdict |
|---|---|---|
| `README.md:8` "On Linux, Bodega's Wine uses wined3d or DXVK." | Linux ships Kron4ek's Wine 11.21 staging WoW64, not Bodega's build (`packaging/linux/assets.json`, `packaging/linux/README.md:22`, `apps/bodega/README.md:42`). Its `dxvk` layer brings DXVK 3.1.1 (D3D8–11) and vkd3d-proton 3.1 (D3D12) (`packages/engine/lib/platform_linux.dart:237`, `packaging/linux/README.md:23-24`). | **Wrong** on the Wine source, and it hides DX12. |
| `README.md:73-76` Mach9: "uses the `Mach9.app` in Applications when it is the version Bodega was checked with, or downloads that version's `Mach9.dmg`" | Bodega asks for Mach9's **latest** GitHub release (`packages/engine/lib/mach9.dart:92`) at or above a minimum version (`mach9.dart:98-100`), checks GitHub's digest and Apple's signature with Mach9's team, and a new version must pass the probe before it stays (`.claude/CLAUDE.md:82`). A `Mach9.app` is looked for in `/Applications` and `~/Applications` (`mach9.dart:736-740`, `platform_mac.dart:400-403`). | **Wrong**: there is no single "checked" version. |
| `README.md:35-36` "the app finds new releases and installs them after checking their SHA-256" | A release build checks GitHub once per start (`apps/bodega/lib/main.dart:44-48`), plus a "Check" button (`updates_row.dart:59`). The dialog offers **Not now** or **Install** (`apps/bodega/lib/app/shared/widgets/update_dialog.dart:115-121`): nothing installs without a click. The SHA-256 comes from the sums file in the same GitHub release (`apps/bodega/lib/data/repository/update_repository_impl.dart:140-165`). | **Misleading**: three of five personas read it as a silent auto-install. The checksum proves an intact download, not who built it; the README should say so. |

## Facts for "What Bodega touches"

### Hosts (every URL in `packages/engine/lib` and `apps/bodega/lib`)

| Host | What for | When | Where |
|---|---|---|---|
| `api.github.com` | Bodega's releases | Once per start (release builds), or Check | `update_repository_impl.dart:21` |
| `api.github.com` | Mach9's latest release | **On its own**: at start and hourly, asked at most once a day (cached in `runtimes/.mach9-latest.json`), on Linux too (no host guard). Found in apply. | `main.dart:55-58`, `backends_bloc.dart:43-49`, `backend_repository_impl.dart:53-57` |
| `api.github.com` | Mach9's latest release; Wine Mono's release | When the user installs the Native engine | `mach9.dart:92`, `mach9.dart:183` |
| `github.com` (release downloads) | Bodega's update; Mach9's DMG; Wine Mono; pinned DXMT and DXVK-macOS (when not bundled); SDL2 | On request, each checked by SHA-256 or digest | `platform_mac.dart:8-19`, `engine.dart:889-893` |
| `raw.githubusercontent.com` | The anti-cheat list (highball-db at pinned commit `f0bf6a2`): fetched once, then cached in `cache/anticheat.json` | First time the catalog needs it | `apps/bodega/lib/data/api/rest_client.dart:6-13`, `anti_cheat_repository_impl.dart:24-35` |
| `raw.githubusercontent.com` | Core fonts and `d3dcompiler_47` (pinned commits) | When the user installs that runtime | `dependencies.dart:159-164` |
| `download.microsoft.com`, `download.visualstudio.microsoft.com`, `us.download.nvidia.com` | Windows runtimes, from each vendor | When the user installs a runtime | `dependencies.dart` |
| Steam, EA, Ubisoft, Battle.net, Epic, GOG and Rockstar CDNs | Each launcher's installer, from its vendor | When the user installs that launcher from the catalog | `packages/engine/lib/catalog_data.dart` |
| `developer.apple.com`, the emulator's official page, GitHub issues and releases pages | Opened **in the browser**, never fetched by Bodega | On click | `backends.dart:75-81`, `switch.dart:134`, `shell_body.dart:40`, `game_repository_impl.dart:17` |

- Per-game fixes are compiled into the app (`packages/engine/lib/fixes_data.dart`, 893 entries), not fetched.
- Game icons are read from local files (`app_icon.dart:58`). No network images.
- **No telemetry:** a search for analytics, crash reporting, Sentry, Firebase, PostHog and Mixpanel in both packages and both pubspecs finds nothing. HTTP is made only from `apps/bodega/lib/data/` (`network_di_module.dart`, `downloader.dart`, `update_repository_impl.dart`) and the engine's download helpers.

### Folders

| Folder | What Bodega does there | Where |
|---|---|---|
| `~/Library/Application Support/Bodega` (Mac); `~/.local/share/bodega` or `$XDG_DATA_HOME/bodega` (Linux) | Bodega's data: bottles, runtimes, backends, cache | `platform_mac.dart:40`, `platform_linux.dart:32-36` |
| `/Applications`, `~/Applications` | Looks for `Mach9.app` and the Switch emulator's app | `platform_mac.dart:400-403`, `switch.dart:1218` |
| `~/Downloads` and its direct subfolders (Mac only) | Lists names to find a file called `prod.keys`; never opens one. Only while the Switch page is open and the keys are missing, every 3 s. macOS asks once for Downloads access (`Info.plist`'s `NSDownloadsFolderUsageDescription`). | `switch.dart` `findSwitchKeys`, `switch_page.dart` `pollEvery` |
| Ryubing's data folder: its portable folder when there is one, else `~/Library/Application Support/Ryujinx` | Keys are copied as they are into `<data>/system/`; **a file with the same name is replaced, with no backup**. Firmware goes to Ryubing's own installer. | `switch.dart:146-154`, `switch.dart:444-490` |
| `~/.switch/prod.keys` | Checked for existence only | `switch.dart:153` |
| Whatever the user picks | Game folders, installers, D3DMetal, keys, firmware | file pickers |

### Signing and quarantine (Mac)

- The app is signed ad hoc, has no Developer ID and is not notarized (`packaging/macos/README.md:43`).
- On first launch it copies its own `Resources/bundle` into its data folder and strips quarantine **only from that copy** (`packaging/macos/README.md:39`).
- Mach9 is copied with `ditto --noqtn`, and only Bodega's copy loses quarantine (`platform_mac.dart:396`, `.claude/CLAUDE.md:82`).
- An emulator's quarantine is never touched (`.claude/CLAUDE.md:87`).
- `Info.plist` has no `LSFileQuarantineEnabled`. The update's DMG is mounted read-only and its app staged with `ditto` (`update_repository_impl.dart:210-236`).

## Facts for "Which engine for which game"

- **Rosetta engine backends** (`platform_mac.dart:286-298`, roles in `platform.dart:33-42`):
  - `d3dmetal` → DirectX 11–12, 64-bit only;
  - `dxmt` / `dxvk` → DirectX 10–11;
  - `dxvk9` → DirectX 9 (with DXMT behind it);
  - `wine` (wined3d) → everything else.
- **Native engine (Mach9):** mtld3d for D3D9, DXMT for D3D10/11, vkd3d-proton for D3D12 (`README.md:6-8`). D3DMetal is not available there (`README.md:84-85`).
- **The engine is fixed when the bottle is created** (`.claude/CLAUDE.md:3`): to move a game, make a new bottle. The README never says so.
- Bodega already picks the backend from the `.exe` and warns about a mismatch (`README.md:21-22`).
- **Catalog:** 7 launchers (Steam, EA app, Ubisoft Connect, Battle.net, Epic Games Launcher, GOG Galaxy, Rockstar Games Launcher; `catalog_data.dart`). 893 per-game configurations from highball-db (843 `community`, 50 `blocked`), and 2 fixes verified on Bodega by hand (Blur, Need for Speed Most Wanted 2012; `bodega_fixes_data.dart`).
  - Nothing in the repo measures fps, battery or "Steam works" in general.

## Facts for "Start here"

- Requirements: Apple silicon, macOS 14 or later, Rosetta 2 (`README.md:41-45`).
- If Rosetta is missing, the setup screen says so and shows the command `softwareupdate --install-rosetta --agree-to-license` to copy (`platform_mac.dart:155-159`, `requirement_card.dart`).
- The Native engine needs macOS 26.4 or later (`README.md:45`).
- Why macOS warns: ad hoc signature, not notarized (`packaging/macos/README.md:43`). The way through is System Settings → Privacy & Security → Open Anyway (`README.md:58-60`).
- The app's first screen is the setup page (`setupRedirect`), then the catalog has one-click launchers.
- No screenshots are in the repo; no setup time has been measured.

## Constraints

- **Language:** everything in git in English (`.claude/CLAUDE.md:7`).
- **Switch text** (`.claude/CLAUDE.md:81, 85, 88`):
  - of the keys and the firmware, only that they come from the user's own console and how Bodega puts them in place;
  - no text on how to obtain or dump anything;
  - nxnative named without a link;
  - no emulator URL besides the official page in `switch.dart`.
- `packages/engine/test/switch_links_test.dart:35,69` scans `README.md` for emulator links: the README must not gain one.
- **No AI attribution;** no commit or push without the user's approval; run `bump-version` before a commit (a README-only change: patch or none, per `AGENTS.md`).
- The panel's other asks (notarization, signed updates, a compat list, AUR/Flathub, Proton/umu, an opt-in Downloads search) are app or release work and the user's decisions: **out of scope here.**

## Open questions for propose

1. **"No telemetry":** the code has none today. Writing it in the README is a promise for the future. OK to state it?
2. **Where things go:** a "Start here" section right after the intro, and a "What Bodega touches" section before "Build from source"? Or the long tables in `docs/`, with a short summary in the README?
3. **Measurements:** no fps, battery or setup-time claims, since none is measured. Say "no numbers yet" plainly?
4. **`apps/bodega/README.md` Linux section** gives no DXVK and vkd3d-proton versions. Fix it too, or only the top README?
5. **Keys replaced with no backup:** document as is. A backup would be app work, out of scope.
