# Proposal · switch-setup

## Why

On 2026-12-03, testing 1.14.0, the user did not know how to set up the Switch page and asked that the app do it by itself. Today the page asks for four steps by hand (exploration, "What the page asks today"): the user must notice what is missing, click "Check again" after installing the emulator, and find their keys with a file picker. The user chose three changes, A, B and D (exploration, "The problem").

## What

- **A · The emulator ticks itself.** While the Switch page shows and no emulator is found, Bodega looks again every 3 s, as D3DMetal's section looks for its dmg. The help line no longer asks for "Check again".
- **B · The keys are found by themselves.** While the keys are missing, Bodega looks for a `prod.keys` by name in Downloads and in its direct subfolders. When it finds one, the keys step offers "Use these keys": one click copies that folder's `.keys` files where the emulator reads them, as "Add keys…" does today.
- **D · A setup checklist.** The status panel becomes "Set up Switch": four steps (emulator, keys, firmware, games), each done, current or to do. Only the current one shows its action and its help. When all four are done, the list folds into one "Ready" line, with the options below as today.
- **The rules say it.** `.claude/CLAUDE.md` and the switch-support spec record that the click on "Use these keys" is the user's pick (the user's decision of 2026-12-03). The Downloads permission prompt names the Switch keys too.

## Not in it

- **C:** finding the firmware by itself. The user said no.
- Downloading, bundling or installing the emulator, keys, firmware or games, or any text on how to get them (`.claude/CLAUDE.md`, "Lines not to cross").
- Unpacking the emulator's `.tar.gz` or moving its app: that would drop the quarantine the Finder keeps, and Bodega never strips an emulator's.
- Copying the keys with no click.
- Linux: Switch is Mac only (`LinuxEmulators` is a stub).
- The CLI: `bodega switch status` stays as it is.

## Impact

| Where | What changes |
|---|---|
| `packages/engine/lib/switch.dart` | New `findSwitchKeys(dir)`, beside `installSwitchKeys` |
| `apps/bodega/lib/domain/repository/switch_repository.dart`, `data/repository/switch_repository_impl.dart` | New `findKeys()` |
| `apps/bodega/lib/app/bloc/switch/` | New `poll` event; `keysFolder` in the state |
| `apps/bodega/lib/app/presentation/switch/` | The page polls; the panel becomes the checklist (new `switch_setup_steps.dart`) |
| `apps/bodega/lib/l10n/app_en.arb`, `app_es.arb` | New step texts; `switchAfterDownload` and `switchKeysHelp` reworded |
| `apps/bodega/macos/Runner/Info.plist`, `en.lproj` and `es.lproj/InfoPlist.strings` | The Downloads prompt names the Switch keys |
| `.claude/CLAUDE.md`, `.sdd/switch-support/specs/platform-and-rules.md` | The decision of 2026-12-03 |

**Risks**

| Risk | What answers it |
|---|---|
| The first look in Downloads shows macOS's prompt | Its text says why, in both languages; a denied folder counts as "nothing found" |
| Polling costs | Only while the page shows and something is missing; with no emulator, a check runs no tool; with it found, the poll only lists Downloads |
| A wrong `prod.keys` (someone else's, an old one) | Bodega shows the folder before the click, copies the files as they are, and the emulator tells whether they work, as today |

**Version:** a new feature, delivered with 1.14.0, which is already a minor raise and not yet released. If it ships after 1.14.0, it is 1.15.0 (`AGENTS.md`).
