# Tasks · switch-setup

In order. Each task names its requirements and its check. `engine/` is `packages/engine/`; the app's commands run in `apps/bodega/`.

- Lines no task crosses: nothing downloads, bundles or installs the emulator, keys, firmware or games; no link but the emulator's official page; no text on how to get any of them; the keys are copied only after the user's click; no `tar`, `xattr -d` or move of the emulator's app (design §6). Agents never start the emulator.
- Every new test fails when its fix is undone (checked by undoing it once).

## Setup

- [x] **T0** Branch `feat/switch-setup` from `fix/user-test-findings` (pull request #44), once the "0 apps" fix is committed there. The `.sdd/switch-setup/` files move with it.
  **Check:** `git log --oneline -1` shows #44's head; `git status` shows only `.sdd/switch-setup/`.

## Engine and rules

- [x] **T1** `findSwitchKeys(dir)` in `switch.dart` (SS1), and the copy of its folder (SS2), with their cases in `engine/test/switch_test.dart`.
  **Check:** `dart analyze && dart test test/switch_test.dart` in `engine/`.
- [x] **T2** The decision of 2026-12-03 in `.claude/CLAUDE.md` and in `.sdd/switch-support/specs/platform-and-rules.md` SN7 and SN21 (SS3).
  **Check:** `grep -n '2026-12-03' .claude/CLAUDE.md .sdd/switch-support/specs/platform-and-rules.md` prints three lines; `dart test test/switch_links_test.dart` in `engine/`.
- [x] **T3** The Downloads prompt in `Info.plist` and both `InfoPlist.strings` (SS4).
  **Check:** `plutil -lint` on the three files; `grep -c 'prod.keys'` gives 1 in each.

## App

- [x] **T4** `findKeys()` in the repository's interface and implementation (SS5), with its case in `test/data/switch_repository_test.dart`.
  **Check:** `flutter test test/data/switch_repository_test.dart`.
- [x] **T5** `keysFolder` in `SwitchState`, `load` and `installKeys` setting it, and the `poll` event (SS6, SS7), with their cases in `test/app/switch_bloc_test.dart`.
  **Check:** `dart run build_runner build --delete-conflicting-outputs`; `flutter test test/app/switch_bloc_test.dart`.
- [x] **T6** The page's 3 s timer (SS8), with its case in `test/app/switch_page_test.dart`.
  **Check:** `flutter test test/app/switch_page_test.dart`.
- [x] **T7** The new and changed texts (SS10).
  **Check:** `flutter gen-l10n`; `flutter test test/l10n_parity_test.dart test/app/text_test.dart`.
- [x] **T8** The checklist, `widgets/switch_setup_steps.dart`, in the panel's place (SS9), with SS9's scenarios in `test/app/switch_page_test.dart`.
  **Check:** `flutter test test/app/switch_page_test.dart`.
- [x] **T9** The four statuses in `test/app/pages_test.dart` (SS11).
  **Check:** `flutter test test/app/pages_test.dart`.

## Whole

- [x] **T10** Everything together (SS12).
  **Check:** in `apps/bodega`, `flutter analyze`, `tool/check_layers.sh` and `flutter test`; in `engine/`, `dart analyze` and `dart test`; at the root, `tool/version.sh check` and switch-support SN11's link greps; `pubspec.lock` unchanged.
- [ ] **T11 (USER)** On the real Mac, in the debug app with the user's own home (SS13).
  **Check:** the user's results in `.sdd/switch-setup/verify.md`.
