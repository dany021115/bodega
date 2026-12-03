# KB: keep the keys that were there

## KB1: A backup before a replacement

When a keys file Bodega copies has the name of a file already in the emulator's `system` folder, Bodega first renames the old file to `<name>.<yyyyMMdd-HHmmss>.bak` beside it, and then copies the new one.

- If that backup name exists, it adds `-2`, `-3` and so on.
- It renames and never opens either file.
- No backup ends in `.keys`.

- *Scenario:* `prod.keys` there, then a new `prod.keys` installed → the folder holds the new `prod.keys` and one `prod.keys.<stamp>.bak` with the old bytes. The old bytes are compared in the test only.
- *Scenario:* two installs in the same second → `….bak` and `…-2.bak`.
- *Scenario:* no file there → no backup.

## KB2: Said to the user

`installSwitchKeys` returns the copied names and the backups.

- **App:** after "N keys files added", one more line, `switchKeysKept`, names each backup (en/es, plural).
- **CLI:** prints both.

- *Scenario:* a bloc test → the state carries the backup names, and a widget test shows the line.

## KB3: The rules record it

- `.claude/CLAUDE.md`'s keys line and switch-support SN21 name the backup, as the user's decision of 2026-12-03.
- README and `docs/what-bodega-touches.md` no longer say "with no backup".

- *Scenario:* grep finds "no backup" nowhere in `README.md` and `docs/`, and `.bak` in both rule texts.
