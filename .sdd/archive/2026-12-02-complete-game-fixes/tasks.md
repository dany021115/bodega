# Tasks · complete-game-fixes

**Branch:** `feat/complete-game-fixes`, on top of `fix/arm64-leftovers` (#39). Its pull request goes into that branch, as the stack's sixth.

## M1 · Importer

- [x] **1.** GF1: add the three variables to `ENV_ALLOWED`, and fix its comment.
- [x] **2.** GF2: keep `file` steps whose path passes the rules, as `{"type": "file", "file", "data", "platforms": ["mac"]}`.
- [x] **3.** GF3 and GF4: the `COVERED` and `NOT_NEEDED` lists, each item with its reason, dropped and counted.
- [x] **4.** GF5: `leftOut` labels instead of `partial`.
- [x] **5.** GF6: the report lines. Regenerate `packages/engine/lib/fixes_data.dart` at the pinned commit.
  - **Check:** the report says 9 entries leave something out.
  - **Check:** a script over the old and new data shows changes only in the 16 entries, and the 7 complete ones have no `leftOut`.
  - **2026-12-02:** done.
    - The report says "leaving something out 9", and `git diff --numstat` gives 16/16 lines: the 16 entries.
    - `tool/test_import_fixes.py` covers every rule (kept, covered, not needed, left out, bad paths).

## M2 · Engine

- [x] **6.** GF7: `FixStep` takes `file` with its path checks; `forRosettaOnly` adds `CX_`.
- [x] **7.** GF12: `GameFix.leftOut`, with `partial` derived from it.
- [x] **8.** GF8: `stepsFor` leaves out `file`.
- [x] **9.** GF9: `fixStepState` for `file`: case-insensitive folder, the prefix-only link guard, and the three states.
- [x] **10.** GF10: `applyFixSettings` checks every step first, backs up once, writes through a temp file, and is refused while the bottle runs.
- [x] **11.** GF11:
  - `SettingNeed.path`;
  - `appNeeds` lists `file` steps;
  - the plan field renamed and including `file`;
  - `settingLine` for `file`.
- [x] **12.** Tests in `fixes_test.dart` and `dependencies_test.dart`, one per scenario of `specs/engine.md`. `dart analyze && dart test` pass.
  - **2026-12-02:** done.
    - The group `game files (GF7-GF11)` holds 6 tests. `dart test` passes 585, 5 skipped.
    - Two deliberate breaks each failed one test: the backup rule written every time, and the folder link guard removed.

## M3 · App

- [x] **13.** Domain:
  - `GameStepKind.gameFile`;
  - `GameConfig.leftOut`;
  - the domain `SettingNeed` gains `path`.
- [x] **14.** Data: the mappers in `game_repository_impl.dart` and `dependency_repository_impl.dart`, for the renamed plan field.
- [x] **15.** Text: the ARB keys of GF13–GF15 in en and es; `stepOf`, `settingLine` and the note texts. Run `flutter gen-l10n`.
- [x] **16.** UI:
  - `dependencies_section.dart`: the note and the no-folder text for `file` rows;
  - `game_detail_page.dart`: the incomplete line.
- [x] **17.** Tests: one per scenario of `specs/app.md`, plus `pages_test` and `l10n_parity_test`. `flutter analyze && flutter test && tool/check_layers.sh` pass.
  - **2026-12-02:** done. 1137 tests pass, and the layers are OK.
  - GF13's text follows its sibling `gamesStepSettingsFile` ("Game file {path}, written when you ask"), and `specs/app.md` says so.

## M4 · Checks

- [x] **18.** **On real files** (no game run, only a headless wineboot): in a temporary `BODEGA_HOME`, with a bottle whose prefix holds a copy of a real Steam folder layout, `bodega deps check` and `bodega fix apply` for portal-2. It writes both files, keeps the backup, and applying twice is a no-op.
  - **2026-12-02:** done with the real runtime (`primer-build`) and a bottle made by `bodega create` (wineboot, headless).
    - `deps check` gave `not applied` twice.
    - `fix apply` kept `autoexec.cfg.bodega-backup` with the user's line, and wrote the recipe's lines.
    - `deps check` then gave `applied` twice.
    - A second apply left `video.txt`'s time unchanged.
    - The bottle was stopped and the temporary home removed.
- [ ] **19.** **By the user:** in the app, on a bottle with a Portal or Portal 2 install, press Apply and see "Applied". The game itself is the user's to open.
- [x] **20.** `tool/version.sh check`: no bump, since 1.13.0 is unreleased. **2026-12-02:** "OK: version 1.13.0 (tag v1.12.0)".
