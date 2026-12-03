# Verify · switch-setup

Run on 2026-12-03, branch `feat/switch-setup` (from #44's head `3d6db52`), working tree uncommitted.

## Found and fixed while verifying

- **SS7:** a poll whose look for the keys failed cleared the folder found before; the spec says a `Left` keeps the state. `_keysFolder` now takes what to keep (`kept:`), null on a load and the state's folder on a poll. New bloc test "a failed look for the keys keeps the folder found before", which fails with the fix undone (`+50 -1`).
- **SS1:** the scenario "`<dl>` at mode 000 gives null" was not tested (only a subfolder at 000 was). Added to "it never opens a file, and a folder it may not list holds nothing".

## Requirements

| Req | Status | Evidence |
|---|---|---|
| SS1 `findSwitchKeys` | Met | `engine/test/switch_test.dart`, group "found by name in Downloads (switch-setup SS1)": top or one folder down, not deeper; newest wins, any case; `title.keys` alone and links give null; mode-000 file found, mode-000 or missing folder gives null; Linux is `NotAvailable`. Undoing the name match, the newest-first sort or `_switchHost()` each fails a test (`+4 -2`, `+5 -1`, `+5 -1`). |
| SS2 the folder copied as a pick | Met | Same group, "the folder found is copied as a pick: its .keys files, and no other (SS2)": copies `prod.keys` and `title.keys`, not `<dl>/other.keys`; `checkSwitch` then gives `keys: true`. `installSwitchKeys` unchanged (`switch.dart`: 0 lines removed, 37 added, one hunk after `_isKeys`). |
| SS3 the decision written down | Met | `grep -n 2026-12-03`: `.claude/CLAUDE.md:84`, `platform-and-rules.md:52` (SN7, "Reading" row), `:156` (SN21). `switch_links_test.dart`: `+29: All tests passed!`. |
| SS4 the Downloads prompt | Met | `plutil -lint`: OK on the three files; `grep -c prod.keys`: 1 in each; the change adds no URL (the one URL line in `Info.plist` is Apple's DOCTYPE). |
| SS5 `findKeys()` | Met | `switch_repository_test.dart`, "the keys are found in the HOME's Downloads, by their folder (switch-setup SS5)". |
| SS6 `keysFolder` in the state | Met | `switch_bloc_test.dart`, group "(switch-setup SS6)": a load looks only while keys are missing; a failed look is nothing found and no error; copying the folder clears it. |
| SS7 `poll` | Met | Group "(switch-setup SS7)": no emulator reads the status (no `games()`/`running()`); emulator found reads only the keys; everything found, only firmware missing, or no status ask nothing; a failed read or look keeps the state; a second poll while one runs is dropped. Undoing `keysFolder: null`, the no-emulator branch or the drop guard each fails a test (`+49 -1`). |
| SS8 the page polls | Met | `switch_page_test.dart`, "polls every 3 s while it shows, and not once it is gone (switch-setup SS8)"; with `_poll.cancel()` removed it fails. |
| SS9 the checklist | Met | `switch_page_test.dart`, group "the status panel (SA14)", 18 tests, including: nothing found (step 1 current, later steps no button, step states by semantics label); keys found in Downloads (folder shown, Use these keys adds `installKeys([folder])`); keys missing with Ryubing (Add keys…, "Add the keys: to do now"); firmware step; all found and no games (Add games); ready (one line, no step, no Check again); a picked copy (Choose Ryubing… under its detail); a native game listed (the no-steps line). Undoing the "current" rule, Use these keys, the Ready line or the picked Choose each fails a test. |
| SS10 texts | Met | The spec's 13 keys match both ARBs exactly, each with a description (script over `specs/app.md`). `l10n_parity_test.dart` + `text_test.dart`: `+207: All tests passed!`, including SA20's scan (no link, CLI verb or guide words; "Downloads", the folder, allowed) and "no text asks to check again once the emulator is in Applications, and the keys help names Add keys… and Downloads". |
| SS11 every screen fits | Met | `pages_test.dart`, "the Switch page fits at {720, 801, 1150, 1921} px (en, es)", 8 tests, five states each (fullest, nothing found, keys found in a long folder, no games yet, ready), with `expectNamedTapTargets`; an overflow fails a widget test. |
| SS12 nothing else moves | Met | The app's Switch code holds no `dart:io`, `Process`, `File(` or `Directory(` but file_selector's `openFile(`; `switch.dart` only adds `findSwitchKeys`; `packages/engine/bin` unchanged; `switch_page.dart` holds no `BlocProvider`; `install-firmware` is still only the table's line. |
| SS13 (USER) on the real Mac | **Pending** | The user has no Switch and so no keys of their own; the emulator part (moving `Ryujinx.app` out of Applications and back) is still to be tried in the debug app. |

## Whole

```
app analyze: No issues found! (ran in 3.5s)
layers: Layers OK
app tests: 01:06 +1240: All tests passed!
engine analyze: No issues found!
engine tests: 01:47 +593 ~5: All tests passed!
version: OK: version 1.14.0 (tag v1.13.0).
SN11 grep (tracked+untracked): []
URLs added by the change: []
install-firmware: 1 line
pubspec.lock: 0 changes
```
