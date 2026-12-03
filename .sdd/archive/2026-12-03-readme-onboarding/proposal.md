# readme-onboarding: proposal

## Why

A simulated launch panel (2026-12-03, `~/Documents/mirofish-bodega/panel-report.md`) agreed on four things the README alone can fix:

- a newcomer can't get past the first sentence;
- nobody can tell what Bodega contacts or reads;
- nothing says which engine suits which game;
- Linux readers can't see what's inside.

The exploration also found three README sentences that are wrong today: Linux's Wine, Mach9's version, and updates that "install" with no word that the user is asked first.

## What

**`README.md`**

1. **Intro.**
   - The first paragraph says in plain words what Bodega is, for which computers, and that it is free.
   - The technical sentence moves under it, with Linux corrected: Kron4ek's Wine 11.21, DXVK for Direct3D 8–11, and vkd3d-proton for Direct3D 12.
   - The "it runs the games we play" line becomes an honest status: each game's page in the catalog shows what is known, and there are no fps or battery measurements yet.
2. **New "Start here"**, right after the intro: the Mac path in six plain steps.
   1. Check your macOS version (Apple menu → About This Mac): 14 or later, and 26.4 for the Native engine.
   2. Download the DMG and drag Bodega to Applications.
   3. The first open: why macOS blocks it (signed ad hoc, no Apple Developer ID, not notarized) and how to click Open Anyway.
   4. If Rosetta is missing, the first screen says so and gives a command to copy.
   5. In Catalog, pick a launcher (Steam, EA app, …) and Install. Bodega makes a bottle, "a mini Windows for your games", and downloads the installer from the vendor's own server.
   6. Play.

   One line sends Linux users to Install.
3. **New "Which engine for which game"**: a short table, DirectX version → what Bodega picks on each engine.
   - Bodega picks it from the `.exe` and warns about a mismatch.
   - The engine is fixed when a bottle is made: to try the other one, make a new bottle.
4. **Fixes in "What it does".**
   - **Updates:** a release build checks once per start, and asks before installing. The SHA-256 comes from the same release, so it proves the download is intact, not who built it.
   - **Switch:** the keys are copied as they are into Ryubing's `system` folder, replacing a file of the same name. On the Mac, while the Switch page is open and the keys are missing, Bodega looks by name for a `prod.keys` in Downloads and offers its folder; nothing is used without a click.
5. **Mach9 paragraph fixed.** Bodega uses the `Mach9.app` in Applications when it is at least as new as Mach9's latest release; otherwise it downloads that release. Either way it checks GitHub's digest and Apple's signature for Mach9's developer, and a new version must pass a test run before it stays.
6. **New short "What Bodega touches"**:
   - no telemetry;
   - what goes over the network and when;
   - which of your folders it reads;
   - a link to the full list.

**New `docs/what-bodega-touches.md`**, the full list:
- hosts: what each is for and when;
- folders;
- signing and quarantine on the Mac;
- the versions inside each release (Mac and Linux), each naming the file in the repo that pins it.

**`apps/bodega/README.md`**: Linux's "Wine and backends" gains the DXVK and vkd3d-proton versions.

**One test**, `packages/engine/test/docs_versions_test.dart`: every version in the docs' versions table must appear in the file that pins it, so a bump that forgets the docs fails.

## Decisions (approved in explore by default)

- **"No telemetry" is stated:** the code has none. It is a promise; breaking it means changing the docs first.
- **Short README, full tables in `docs/`.** `docs/` is a new folder, holding one file.
- **No numbers:** fps, battery and setup time are not measured, so none are given.
- **No backup of replaced keys:** documented as it is. A backup is app work, out of scope.

## Out of scope (app or release work, and the user's decisions)

- Notarization, signed updates, notify-only updates and artifact attestations.
- A public compatibility list, and moving a bottle between engines.
- AUR, Flathub, Steam Deck and a Proton/umu runner.
- An opt-in Downloads search or a Switch module that is off by default.
- Screenshots.
- A maintainers file.

## Impact

- Files:
  - `README.md`;
  - `docs/what-bodega-touches.md` (new);
  - `apps/bodega/README.md`;
  - `packages/engine/test/docs_versions_test.dart` (new).
- No app code changes, and no version bump: `AGENTS.md:11` says docs-only changes don't raise the version, and the test ships in no package.
- The branch is `docs/readme-onboarding`, from `feat/switch-setup`, because the README describes #45's Downloads search. Its PR base is `feat/switch-setup`.
