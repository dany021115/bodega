# Spec · engine and rules

Requirements SS1..SS4. `engine/` is `packages/engine/`, where `dart test` runs; `lib/` and `test/` are under `apps/bodega/`. "The test Mac" is `switch_test.dart`'s `TestMac` with `MacEmulators(root: <tmp>, …)` and `HOME=<tmp>/home` (switch-support SE23). `<dl>` is a test's `<tmp>/home/Downloads`.

## SS1 · `findSwitchKeys(dir)` finds keys by name

`switch.dart` shall add `Future<String?> findSwitchKeys(String dir)`, beside `installSwitchKeys`.
- It looks for a file named `prod.keys` (any case) in `dir` and in each direct subfolder of `dir`, and returns **the folder** that holds the newest one by modification time, or null.
- It lists folders without following links (`followLinks: false`), never enters a link to a folder, and never goes deeper than one level.
- It only lists names and stats: it never opens, reads, sizes or hashes a file, so a `prod.keys` at mode 000 is found.
- A folder it may not list (missing, mode 000, or macOS's Downloads permission denied) counts as holding nothing, never an error.
- Where the host has no emulators it throws `NotAvailable`, before it reads anything (as SE9).

Scenarios:
- **Given** `<dl>/prod.keys`, **then** it returns `<dl>`.
- **Given** `<dl>/keys/prod.keys` and nothing at the top, **then** it returns `<dl>/keys`; **given** `<dl>/a/b/prod.keys` alone, **then** null.
- **Given** `<dl>/old/prod.keys` modified yesterday and `<dl>/new/PROD.KEYS` today, **then** `<dl>/new`.
- **Given** `<dl>/link`, a link to a folder that holds `prod.keys`, **then** null.
- **Given** `<dl>/title.keys` alone, **then** null: `prod.keys` is what the emulator needs.
- **Given** `<dl>/prod.keys` at mode 000, **then** `<dl>`; **given** `<dl>` at mode 000, or no `<dl>`, **then** null. (Skipped as root.)
- **Given** `LinuxEmulators`, **then** it throws `NotAvailable` and lists nothing.

## SS2 · The found folder is copied as a pick

`installSwitchKeys(home, [folder])` stays as it is: a folder source gives its `.keys` files, one level, copied as they are.
- **Given** `<dl>/keys/` with `prod.keys` and `title.keys`, and `<dl>/other.keys`, **when** `installSwitchKeys(home, [findSwitchKeys(<dl>)], env)` runs on the test Mac with no data folder, **then** it copies `prod.keys` and `title.keys` into `<tmp>/home/Library/Application Support/Ryujinx/system/`, and not `other.keys`; `checkSwitch` then gives `keys: true`.

## SS3 · The decision is written down

- `.claude/CLAUDE.md`'s "Lines not to cross", the line that starts "Bodega never reads, validates or decrypts keys", shall add: "A click on the keys Bodega found by name in Downloads, which shows their folder first, is that pick (the user's decision of 2026-12-03)."
- `.sdd/switch-support/specs/platform-and-rules.md` shall say the same in SN7's "Reading" row and in SN21.
- Neither may add text on how to get keys, firmware, games or the emulator.

Check: `grep -n '2026-12-03' .claude/CLAUDE.md .sdd/switch-support/specs/platform-and-rules.md` prints three lines. SN11's link greps print what they printed before.

## SS4 · The Downloads prompt names the Switch keys

The text of `NSDownloadsFolderUsageDescription` shall name both uses: D3DMetal's Game Porting Toolkit, and the user's Switch keys (`prod.keys`), which Bodega puts where the emulator reads them. It changes in `macos/Runner/Info.plist`, `en.lproj/InfoPlist.strings` and `es.lproj/InfoPlist.strings` (Spanish only in the last).
- Check: `plutil -lint` passes on the three files; `grep -c 'prod.keys'` gives 1 in each; no URL.
