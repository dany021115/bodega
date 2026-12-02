# Design · complete-game-fixes

## `file` rides on `ini`'s path

**The shared path:** both are a change to the game's own files that the user applies once (D9). So `file` shares everything:
- `SettingNeed`, `fixStepState` and `applyFixSettings`;
- the app's dependencies row and `NeedItem.settings(fix)`;
- `bodega deps`.

**Why not a second pipeline:** it would show the user two "apply" places for the same kind of change.

**The differences:**
- An `ini` step edits one value. A `file` step replaces the whole file, hence the backup.
- An `ini` file appears on the game's first run, so "Open the game once first". A `file` step's folder appears when Steam installs the game, so "Install the game first".

## The backup

**The rule:** `<file>.bodega-backup` is written only when the file is there with other contents and no backup exists yet.
- **The first backup is the user's version.** A later Apply, say after the game rewrote the file, never overwrites it.
- **The game ignores the extra file:** Source reads `autoexec.cfg` and `video.txt` by name.

**Not built:** a "restore" action. The backup sits next to the file, and the note names it. Add one if users ask.

## Paths

**What the importer accepts:** only `Program Files (x86)/Steam/steamapps/common/...`. That is the one Steam library Bodega knows (`apps.dart:451`), and the root of every `file` step at the pinned commit.

**How the engine finds a path:**
- Every segment is found without case (`findCI`), as Steam games are.
- The folder found is then resolved and must stay under the prefix's real path.
- The file, when it exists, must be a regular file that also resolves inside the prefix.

This is the `_settingsFile` guard, with the prefix as the only allowed root: game folders are never under the host's HOME.

## `leftOut` labels

**What a label is:** an identifier, not prose. A variable's name, `copy d3d9.dll`, or a step type.
- The app shows them under an ARB sentence. No text is generated from them.
- The importer's English report keeps its own fuller lines.

## Covered and not needed: lists, not rules

**Why lists:** each item names exactly what it matches, and why. So a new recipe step of the same kind still lands in `leftOut` until someone checks it against Bodega's files.
- `HB_FIBER_MIRROR` is covered only at `0`.
- `sync` only at `msync`.

## The step kinds Bodega does not build

**`copy`:** at the pinned commit, its two uses are csgo-legacy (VAC, held back by decision 2) and RaceRoom, whose source is Highball's `d9vk-modern` d3d9. Bodega's nearest is `dxvk9`, which has no pin.

**`dxvkconfig`:** its one use is not needed (GF4).

When a recipe brings a use that can run, the kind gets its own change.
