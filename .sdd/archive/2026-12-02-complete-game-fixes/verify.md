# Verify · complete-game-fixes

Run on 2026-12-02, on branch `feat/complete-game-fixes`: `fix/arm64-leftovers` (`c1cfbfe`) plus the uncommitted work.

## Commands and their output

```
$ python3 -I tool/test_import_fixes.py
import_fixes: ok

$ python3 -I tool/import_fixes.py --src <highball-db bc72f85> --out <tmp>
  with steps 26, with a backend 412, blocked 50, with reports 771, with runtimes 3, leaving something out 9
  covered CX_APPLEGPTK_LIBD3DSHARED_PATH: 1
  covered HB_FIBER_MIRROR: 1
  covered sync: 1
  not needed counter-strike-2 dxvkconfig: 1
$ cmp <tmp> packages/engine/lib/fixes_data.dart        -> identical
$ git diff --numstat origin/main -- packages/engine/lib/fixes_data.dart
16	16	packages/engine/lib/fixes_data.dart

$ (packages/engine) dart analyze
No issues found!
$ dart test test/fixes_test.dart --plain-name 'game files' -r expanded
game files (GF7-GF11) a folder or a file that leads out of the prefix is refused (GF9)
game files (GF7-GF11) a path that is not plain, or no data, is corrupt (GF7)
game files (GF7-GF11) an open bottle is refused (GF10)
game files (GF7-GF11) the needs list each file under steamapps/common, and the plan holds them (GF11)
game files (GF7-GF11) the shipped data: seven fixes are whole, nine name what they leave out, and game files are never part of a launch (GF2, GF5, GF8, GF12)
game files (GF7-GF11) where it stands, and applying it once: the user's own file is kept, the first time only (GF9, GF10)
$ dart test
01:36 +585 ~5: All tests passed!

$ (apps/bodega) flutter analyze
No issues found! (ran in 2.7s)
$ tool/check_layers.sh
Layers OK
$ flutter test test/app/games_page_test.dart test/app/dependencies_section_test.dart test/app/text_test.dart test/app/pages_test.dart test/l10n_parity_test.dart
00:25 +569: All tests passed!
$ flutter test
00:37 +1137: All tests passed!

$ tool/version.sh check
OK: version 1.13.0 (tag v1.12.0).
```

**The data, read from the regenerated `fixes_data.dart`:**
- No entry has a `partial` key.
- `leftOut` entries: csgo-legacy, detroit-become-human, detroit-become-human-demo, microsoft-flight-simulator-2024, onimusha-way-of-the-sword-benchmark, onimusha-way-of-the-sword-demo, pragmata-sketchbook-demo, raceroom-racing-experience, the-sims-legacy-collection.
- The `file` steps of portal-1 (1), portal-2 (2) and nuclear-option (1) equal the recipes' `path`/`contents` byte for byte.

**On real files** (tasks.md, task 18):
- **Setup:** the real runtime, and a bottle made by `bodega create` (headless wineboot).
- **Before:** `deps check` printed `file Portal 2/portal2/cfg/video.txt not applied (fix portal-2)`, and the same for `autoexec.cfg`.
- **Apply:** `fix apply` kept the user's line in `autoexec.cfg.bodega-backup`.
- **After:** `deps check` printed `applied` twice.
- **Again:** a second apply left `video.txt`'s time unchanged.

## Requirement by requirement

| Req | Met | Evidence |
|---|---|---|
| GF1 · three more variables | yes | detroit-become-human has both `MVK_CONFIG_*` env steps; tomb-raider has `CX_FWD_COMPAT_GL_CTX` and no `leftOut`. The `ENV_ALLOWED` comment names the Bodega file that reads each. |
| GF2 · `file` steps | yes | portal-2's two `file` steps, byte for byte. `test_import_fixes.py` asserts the kept step, and that `../`, absolute and `Windows/` paths are left out as `file`. |
| GF3 · covered | yes | Report: `covered` ×3. Diablo II and Forza have no `leftOut`. The test asserts that `HB_FIBER_MIRROR=1` and `sync: none` are left out. |
| GF4 · not needed | yes | Report: `not needed counter-strike-2 dxvkconfig: 1`. CS2 has no `leftOut`. The test asserts that another game's `dxvkconfig` is left out. |
| GF5 · `leftOut` | yes | csgo-legacy `["copy d3d9.dll"]`, onimusha demo `["HB_TSSHIM_ATOMIC64"]`, detroit `["HB_MVK_LENIENT_INTERFACES"]`. No `partial` key anywhere. |
| GF6 · report and result | yes | "leaving something out 9" and the covered and not-needed lines. 16/16 changed lines: the 16 entries. |
| GF7 · `file` kind, `CX_` Rosetta-only | yes, with one gap | The test "a path that is not plain, or no data, is corrupt" covers `../`, `/`, `\`, `//` and missing data. Tomb Raider's step is `forRosettaOnly`. **Gap:** the Mach9 launch that logs the skip is not run again for `CX_`. It is the same `_stepsFor` path that PE6's tests cover for `MVK_`/`DXVK_`. |
| GF8 · never at launch | yes | portal-1 and nuclear-option: `active` is empty and `needsLaunchEnv()` is false. portal-2's `active` has no `file`. |
| GF9 · state | yes, with one gap | noFile, then notApplied (missing, and different), then applied. A folder link and a file link out of the prefix are both `UnexpectedLink`. Two deliberate breaks each failed a test. **Gap:** the case-insensitive lookup is `findCI`'s, already tested; the Mac's file system ignores case, so the new test cannot show it. |
| GF10 · apply | yes | MissingFile ends with `Portal 2/portal2/cfg`, and nothing was written. The backup holds the user's line, and stays after the game rewrites the file. A second apply leaves `video.txt` untouched. An open bottle gives `BottleOpen`. With a link out at `autoexec.cfg`, `video.txt`, which comes first, is not written either: every step is checked first. |
| GF11 · needs, plan, CLI | yes | `appNeeds` paths `Portal 2/portal2/cfg/video.txt` and `…/autoexec.cfg`. The `settingLine` text is "no folder yet: install the game". `gamePlan(...).files` holds two `file` steps. The CLI prints `file …` and `file: …` on the real bottle. |
| GF12 · `GameFix.leftOut` | yes | RaceRoom is partial with `["copy d3d9.dll"]`, and its opt-in is not offered. Bodega's own fixes have an empty `leftOut` (they are among the complete ones the tests read). |
| GF13 · a game file among the changes | yes | games_page_test "a game file is among the changes…" finds `gamesStepGameFile('Portal/portal/cfg/autoexec.cfg')`. text_test checks the English sentence. The text was reworded in apply, to match its sibling, and `specs/app.md` was updated. |
| GF14 · applying it in the app | yes | dependencies_section_test "a game file…": the line, the note naming `autoexec.cfg.bodega-backup`, "Install the game first" without its folder, one Apply, and `NeedItem.settings('portal-2')`. text_test: `settingNote` for each state, in en and es. |
| GF15 · incomplete line | yes | games_page_test finds `gamesLeftOut(2, 'HB_TSSHIM_ATOMIC64, copy d3d9.dll')`, and no "Incomplete" without `leftOut`. text_test checks the 1-step English sentence and the Spanish plural. `pages_test`'s long game has a game file and three left-out labels, and nothing overflows at any width in en and es. |

## Still open

- **Task 19, by the user:** in the app, on a bottle with Portal or Portal 2 installed, press Apply and see "Applied". The game itself is the user's to open.

## Correction, after the user test (2026-12-02)

**GF13 was not met in the real app.** The game page built its steps from `ini` steps only (`game_repository_impl.dart`). The tests above built `GameConfig` by hand, so they never saw it. The user test found it (`reviews/2026-12-02-user-test`, F-04).

**The fix:**
- The page now takes every step the user applies (`step.byUser`).
- `game_repository_test.dart` checks Portal 2's two game files from the shipped data. It failed without the fix.

**The same test (F-11) found something GF14 allowed but the screen hid:** each pending row of a fix had its own Apply, which applied them all.
- **Now:** the fix's first pending row offers one Apply, worded "Apply all 2" when there are several.
- **After Apply,** a row whose game file was kept beside it says so (`SettingNeed.backup`).
