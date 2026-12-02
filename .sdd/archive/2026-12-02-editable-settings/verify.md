# Verify · editable-settings

**Run:** 2026-12-02, on `feat/editable-settings` (uncommitted, from `f882558`), on the user's Mac.

## Commands and their output

```
$ python3 -I tool/test_import_fixes.py
import_fixes: ok
$ git diff --word-diff=porcelain packages/engine/lib/fixes_data.dart   (changed words)
  16 +"partial": true,
```

The 16 partial entries are:
- `counter-strike-2`
- `csgo-legacy`
- `detroit-become-human`
- `detroit-become-human-demo`
- `diablo-ii-resurrected`
- `forza-horizon-6`
- `microsoft-flight-simulator-2024`
- `nuclear-option`
- `onimusha-way-of-the-sword-benchmark`
- `onimusha-way-of-the-sword-demo`
- `portal-1`
- `portal-2`
- `pragmata-sketchbook-demo`
- `raceroom-racing-experience`
- `the-sims-legacy-collection`
- `tomb-raider-iv-vi-remastered`

```
packages/engine$ dart analyze
No issues found!
packages/engine$ dart test test/editable_settings_test.dart
ES2 (4), ES3 (3), ES5, the bottle's variables, ES6 (2) … +11: All tests passed!
packages/engine$ dart test test/fixes_test.dart --plain-name ES4
00:04 +1: All tests passed!

apps/bodega$ flutter analyze
No issues found!
apps/bodega$ tool/check_layers.sh
Layers OK
apps/bodega$ flutter test <the new and touched test files>
00:04 +67: All tests passed!
apps/bodega$ flutter test test/app/pages_test.dart test/l10n_parity_test.dart test/app/text_test.dart
00:26 +546: All tests passed!
apps/bodega$ flutter test
00:38 +1109: All tests passed!
# after the missing checks were added (2026-12-02)
apps/bodega$ flutter analyze && tool/check_layers.sh && flutter test
No issues found!
Layers OK
00:35 +1116: All tests passed!
$ tool/version.sh check
OK: version 1.12.0 (tag v1.11.0).
```

**The whole engine suite:**
- In apply it passed once with 575 tests.
- Two later full runs each failed 2 PE12 tests ("moving a bottle to Native"): `BottleOpen: the bottle Games is open`. They were different tests each time, and `test/mach9_test.dart` alone passes (77 tests, twice).
- See "PE12 on main" below.

## Requirements

| Req | Status | Evidence |
|---|---|---|
| ES1 partial entries | ✅ | `test_import_fixes.py` ok; the diff is only 16 `partial` keys; RaceRoom is among them and Half-Life 2 is not |
| ES2 which steps run | ✅ | 4 ES2 tests, including the shipped Half-Life 2 and RaceRoom |
| ES3 opting in | ✅ | 3 ES3 tests: `settings.json`, the plan, `last-env`, `reg.log` add and delete, `BadChoice`, `AppNotFound`, and `setGameConfig` off |
| ES4 CLI | ✅ | the `cliMain` ES4 test: `optin` on, `show` on/off, partial not offered, exit 1 |
| ES5 a program's backend | ✅ | the ES5 test |
| ES6 hidden apps | ✅ | 2 ES6 tests |
| EA1 the bottle's variables | ✅ | **Tested:** bloc (a map is saved, a bad line is an error, empty removes them), repository (saved and read back), dialog (shows them and gives back the text), and `pages_test` (the row fits). **Added after verify:** the row's text, "2 variables" and "None" (`bottle_detail_page_test.dart`). |
| EA2 a program's backend | ✅ | **Tested:** the bloc starts from the exception, sends a changed one and nothing when untouched, and starts at automatic with no exception. The repository sets, keeps, changes and removes it, with `backendChoices`. The narrow dialog no longer overflows. **Added after verify:** the picker shows `dxmt` and offers Automatic, `wine` and `d3dmetal`, and picking sets the state; the Steam note shows for `steam:` keys only (`edit_app_dialog_test.dart`). |
| EA3 headless | ✅ | **Tested:** the widget test shows the setting and sends `setHeadless(false)`. **Added after verify:** the repository round trip, where `setHeadless(false)` shows in the status and in `switchSettings` (`switch_repository_test.dart`). |
| EA4 opt-in | ✅ | **Tested:** the row has the switch and it sends `setOptIn`; there is none when partial, not opt-in, or the configuration is off; the bloc reloads; the repository offers Half-Life 2, takes it and writes `optIn`. |
| EA5 removed apps | ✅ | **Tested:** the bloc restores and reloads; the dialog lists the apps with Restore; the repository hides a Steam game, lists it and restores it. **Added after verify:** "1 removed app", and no row at 0 (`bottle_detail_page_test.dart`). |
| EA6 text and checks | ✅ | 16 keys in both ARBs (parity passes); `pages_test` passes in en and es at every width; analyze, tests and layers pass |
| T13 the user's checks | ⏳ | the app was launched in debug; the user has not reported on the five checks yet |

## PE12 on main

The full engine suite was run twice on a clean `origin/main` worktree, to see whether the PE12 failures come from this change. The result:

```
run 1: 01:47 +562 ~5 -1: Some tests failed.   (not a PE12 test)
run 2: 01:52 +563 ~5: All tests passed!
```

**Reading it:**
- The whole suite is unstable on `main` too: one failure in one of two runs. PE12 itself did not fail there in those two runs.
- **What fails in PE12** is `BottleOpen` from `moveToNative` (`mach9.dart:880`). It comes from `_serverRunning` (`engine.dart:1073`), which takes a bottle as open when the fake `wineserver -w` takes more than one second to return.
- That happens under load:
  - the full suite runs files in parallel;
  - this branch adds 12 tests;
  - during the second run, the debug app was also building and running.
- `mach9_test.dart` alone passes every time.
- **This change's only edit to that path** copies `optIn` when a bottle moves (`mach9.dart:937`). It cannot make a bottle look open.
- **Verdict:** not caused by this change. It is a one-second timing check that is fragile under load, and it would be worth a fix of its own (out of scope).
