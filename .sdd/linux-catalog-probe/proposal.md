# Proposal · linux-catalog-probe

Input: the 2026-12-03 launch panel (simulated readers, not real reports) and a check of the Linux build on CachyOS (GNOME, Wayland, Bodega 1.11.0). Issue #47.

## Why

- **The catalog speaks for macOS on Linux.** All seven entries were seen on a Mac: Steam "tested on an M2 Pro, macOS 27.0.1", "under Rosetta it takes 15-25 min", "quit the native Mac Steam". The app and the CLI show that as if it held anywhere.
- **A Mac result refuses an install on Linux.** Epic Games Launcher and GOG Galaxy are `blocked` from Highball's macOS runs, and `installEntry` throws `CatalogBlocked` on Linux, where nobody has tried them.
- **The Linux probe skips Direct3D 9.** `bodega backend test dxvk` runs D3D11 at 64 and 32 bits and D3D12 at 64 bits. Most old games are 32-bit D3D9, which DXVK serves with its own `d3d9.dll`. The Mac's `dxvk9` probes both sizes.

## What

1. **A catalog entry says where it was seen.** `CatalogEntry.platforms` lists the hosts (`HostPlatform.id`); an entry that names none was seen on `mac`, where the catalog was made. On a host that is not in it:
   - its status is `untested` (`statusHere`), whatever was recorded, a `blocked` included;
   - `installEntry` refuses it only when `statusHere` is `blocked`, so a Mac verdict never refuses an install on Linux;
   - `bodega catalog show` says "nobody has tested it on Linux. What follows was seen on Mac", and `catalog list` shows the status here;
   - the app shows an `Untested` chip, and in place of the status note on the add-app card, or above it on the app's page, "Nobody has tested this app on Linux. What this page says was seen on Mac."
2. **The Linux `dxvk` probe adds `(32, 9)` and `(64, 9)`.**

## Decisions

1. **The notes stay.** The notes and known issues come from the same Mac runs, and some hold anywhere (Steam's GPU acceleration in web views, the overlay). The line above them says where they were seen; none is hidden by guessing at its words.
2. **`blocked` is not kept on Linux.** Epic's DP-07 and GOG's closing sign-in are Wine behaviors that may well repeat on Linux, but no one has shown it. The text that follows the status says what the Mac saw, and the user decides.
3. **The field is optional, defaulting to `mac`.** Seven entries and five test fixtures need no edit now. Whoever tests an entry on Linux adds `"platforms": ["mac", "linux"]`, and its recorded status then applies there.
4. **No new status.** `untested` already means "nobody tested it with the Wine that Bodega uses" (`catalogStatusUntested`).
5. **The probe's Wine backend is left as it is.** `wine` keeps its single D3D11 case; wined3d's D3D9 is not what the change is about.

## Impact

- **Engine:** `catalog.dart` (`platforms`, `verifiedHere`, `statusHere`, `seenOn`, the install gate), `bin/bodega.dart` (`catalog list` and `show`), `platform_linux.dart` (`probeCases`).
- **App:** `CatalogApp` gains `verifiedHere`, `system` and `seenOn`; the repository fills them from the engine; the page and the add-app card word it from one new key, `catalogNotTestedHere`, in both ARBs.
- **Mac:** unchanged. Every entry is seen there, so `statusHere` is the recorded status.
- **Compatibility:** none to migrate. `catalog_data.dart` has no new field.

## Risks

| Risk | Answer |
|---|---|
| A Linux user installs Epic or GOG and it fails as on the Mac | The page says the Mac result in its first lines, and the status is Untested. |
| The `platforms` default hides a Linux entry added later by hand | A test pins that an entry naming `linux` keeps its recorded status there. |
| The D3D9 probe needs a display | The probe makes a hidden window, as on the Mac; it passed at 32 and 64 bits in a GNOME Wayland session. |

## Not in it

- Linux data for the 893 games: all their steps are `mac`, and no Linux backend is recorded.
- umu or Proton, Wayland driver choice, Gamescope, Steam Deck, per-game `.desktop` shortcuts.
- The README's Linux versions and "what Bodega touches": PR #46.
