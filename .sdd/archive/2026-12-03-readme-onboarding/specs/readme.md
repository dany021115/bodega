# readme-onboarding: spec

Every fact in the new text must match the code at the time of writing. The source of each fact is listed in `exploration.md`.

## RO1: Plain intro

**The README's first paragraph says:**
- what Bodega is (a launcher for Windows games);
- for which computers (Apple silicon Macs, x86_64 Linux), plus Switch games on the Mac through an emulator you install;
- and that it is free and open source.

**The first paragraph must not name** Wine backends, engines or "prefix".

**The technical paragraph after it says, for Linux:** Kron4ek's Wine 11.21 staging, DXVK for Direct3D 8 to 11, and vkd3d-proton for Direct3D 12.

**The status line says** that each game's page in the catalog shows what is known about it, and that there are no fps or battery measurements yet.

- *Scenario:* the first paragraph (lines up to the first blank line after the title) matches none of `wined3d|DXMT|DXVK|D3DMetal|Mach9|prefix|Rosetta`, case-insensitive.
- *Scenario:* the README no longer contains "Bodega's Wine uses wined3d or DXVK".

## RO2: Start here

A `## Start here` section comes right after the intro, before `## What it does`. It has the Mac path in numbered steps, in plain words:

1. Check the macOS version: Apple menu → About This Mac. It needs 14 or later, and 26.4 or later for the Native engine.
2. Download the DMG from Releases and drag Bodega to Applications.
3. The first open is blocked. Why: the app is signed ad hoc, without an Apple Developer ID, and isn't notarized. How to get through: System Settings → Privacy & Security → Open Anyway.
4. If Rosetta is missing, Bodega's first screen says so and gives a command to copy into Terminal.
5. New bottle → name → create. "Bottle" is explained in one plain line.
6. In the bottle: Add app → Popular → a launcher (Steam, EA app, Ubisoft Connect, Battle.net, Epic Games Launcher, GOG Galaxy or Rockstar Games Launcher). Bodega downloads the installer from that vendor's own server and runs it.
7. Play: start the launcher from the Library.

*Amended in verify (2026-12-03):* the catalog has no sidebar entry; the app reaches it through a bottle's Add app → Popular, so the steps follow that path.

One line sends Linux users to the Install section.

**It gives no time estimate of its own.** The only exception is the app's own words for the first bottle (`newBottleNote`: "a few minutes").

- *Scenario:* `## Start here` is the first `##` heading of the README.
- *Scenario:* the section names "Open Anyway", "About This Mac", "Rosetta", "Popular" and "bottle".

## RO3: Which engine for which game

**A short table maps each kind of game to what Bodega picks:**

| Game uses | Rosetta engine | Native engine (Mach9) |
|---|---|---|
| Direct3D 9 | wined3d; DXVK's d3d9 (`dxvk9`) can be chosen | mtld3d |
| Direct3D 10–11 | DXMT, then DXVK | DXMT |
| Direct3D 12 | D3DMetal when imported and the game is 64-bit; otherwise Wine's own | vkd3d-proton |
| Anything else | wined3d | Mach9's default |

**Around the table, the section says:**
- On the Rosetta engine, Bodega reads the `.exe` and picks the backend; on the Native engine, Mach9 picks it (`auto`). Either way, the user may change it. *Amended in verify (2026-12-03):* Bodega scans no `.exe` to pick on Mach9 (`runtimes.dart`'s `_mach9Choice`).
- The engine is fixed when a bottle is made: to try the other, make a new bottle.

- *Scenario:* every cell matches `platform_mac.dart`'s `defaultBackend` and `backendFits`, and the Mach9 column matches the intro. Before writing it, check Mach9's backend names with `bodega backend list --runtime mach9`, or the engine's Mach9 backend table.
- *Scenario:* the words "fixed when" (or equivalent) and "new bottle" appear in the section.

## RO4: Mach9 text is right

The Native engine paragraph says:
- Bodega uses the `Mach9.app` in Applications when it is at least as new as the latest Mach9 release Bodega knows of (offline, the last one it saw). *Amended in verify:* offline, Bodega compares with its saved answer and does not simply take the app;
- otherwise it downloads that latest release's DMG, checked against GitHub's digest;
- it checks Apple's signature for Mach9's developer;
- it needs Mach9 0.4.0 or later;
- a new version must pass a test run before it stays.

- *Scenario:* the README no longer contains "the version Bodega was checked with". The new text matches `mach9.dart`'s `installMach9` and `mach9Latest`.

## RO5: Updates text is right

The Updates bullet says:
- a release build checks GitHub once per start, and there is a check button in Backends;
- Bodega asks before installing (Not now / Install);
- the SHA-256 it checks comes from the same GitHub release, so it proves the download is intact, not who built it;
- `.deb` and Arch users get the command to run.

- *Scenario:* the README no longer says the app "installs them" without saying it asks first.

## RO6: Switch text is right and within the rules

The Switch bullet adds:
- the keys are copied as they are into the `system` folder of Ryubing's data folder, replacing a file of the same name;
- on the Mac, while the Switch page is open and the keys are missing, Bodega looks by name for a `prod.keys` in Downloads and the folders right inside it (not deeper), never opens it, and offers its folder: nothing is copied without a click.

**Nothing explains** how to obtain or dump keys, firmware or games. nxnative has no link. No emulator URL appears.

- *Scenario:* `dart test test/switch_links_test.dart` passes in `packages/engine`.
- *Scenario:* a grep of the changed files for `dump|decrypt|obtain` and for `ryujinx\.|ryubing\.|git(hub|lab)\.com/[^ )]*ryu` is empty.

## RO7: What Bodega touches (README)

A short `## What Bodega touches` section says:
- **No telemetry:** Bodega sends nothing about you or your games.
- **On its own, it contacts only:**
  - GitHub, once per start in a release build, to look for an update;
  - GitHub, once, for the anti-cheat list, which it then keeps.
- **Everything else is a download you ask for,** from the source's own server, checked by SHA-256 or digest:
  - an installer, from its vendor;
  - a Windows runtime, from Microsoft or NVIDIA;
  - Mach9 and Wine Mono, from GitHub.
- **Which of your folders it reads:**
  - Applications, for Mach9 and the emulator;
  - Downloads, only for the Switch keys as in RO6;
  - what you pick.
- A link to `docs/what-bodega-touches.md`.

- *Scenario:* the section exists and links to a file that exists.

## RO8: The full list (docs)

`docs/what-bodega-touches.md` holds:
- **Hosts:** a table of host, what for, and when.
- **Folders:** a table of folder and what Bodega does there.
- **Signing and quarantine on the Mac:**
  - ad hoc signature;
  - quarantine stripped only from Bodega's own copies;
  - never from an emulator.
- **Versions inside a release:** a table of component, version, and the repo file that pins it.
  - Mac: Wine source, MoltenVK, DXMT, DXVK-macOS, SDL2.
  - Linux: Wine, DXVK, vkd3d-proton.

**It has no per-line code references,** since they would go stale.

- *Scenario:* every host in `exploration.md`'s table is in the docs' hosts table, and no other.

## RO9: Linux app README

`apps/bodega/README.md`'s "Wine and backends" names DXVK 3.1.1 and vkd3d-proton 3.1.

## RO10: Versions don't go stale

`packages/engine/test/docs_versions_test.dart` reads the versions table of `docs/what-bodega-touches.md`. For each row, it checks that the version appears in the file that row names.

- *Scenario:* the test passes.
- *Scenario:* changing a version in the docs to `9.9.9` makes it fail. This is checked once in verify, then reverted.

## RO11: Project rules

- **Language:** all text is in English.
- **Links:** every relative link in the changed files points to a file that exists.
- **Versions:** `tool/version.sh check` passes with the version unchanged.
- **Commits:** no commit or push without the user's approval, and no AI attribution in them.
