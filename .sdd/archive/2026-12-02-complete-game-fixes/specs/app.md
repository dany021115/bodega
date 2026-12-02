# Spec · app (`apps/bodega`)

Every text comes from the ARBs, in English and Spanish. Step labels from the data (variable names, file names) are identifiers, shown as they are.

## GF13 · A game file among a configuration's changes

**The step:** `GameStepKind` gains `gameFile`. A `file` step maps to it, with its path relative to `steamapps/common/`.

**Its text**, worded as its sibling `gamesStepSettingsFile` (changed in apply, 2026-12-02):
- en: `Game file {path}, written when you ask`
- es: `Archivo del juego {path}, se escribe cuando lo pidas`

**Scenario:** portal-1's game page lists `Game file Portal/portal/cfg/autoexec.cfg, written when you ask`.

## GF14 · Applying a game file

**In the dependencies section**, a `file` need shows `Game file: {path}` and the fix it comes from.
- **When `notApplied`**, it shows the Apply button and the note:
  - en: "Bodega writes this file. If the game already has one, Bodega keeps it as {name}.bodega-backup."
  - es: "Bodega escribe este archivo. Si el juego ya tiene uno, Bodega lo guarda como {name}.bodega-backup."
- **When `noFile`**, it shows the note:
  - en: "Install the game first"
  - es: "Instala el juego primero"

  The `ini` steps keep "Open the game once first".
- **When `applied`**, it shows the "Applied" chip.

Apply goes through the existing path (`NeedItem.settings(fix)`), so one press applies all of the fix's settings and files.

**Scenarios:**
- portal-2 not applied: two rows, each with Apply and the note naming `video.txt` or `autoexec.cfg`.
- portal-2 without its folder: both rows say "Install the game first", with no Apply.
- After Apply: both rows say "Applied".

## GF15 · An incomplete configuration says so

**The data:** `GameConfig` gains `leftOut` (`List<String>`).

**On the game page**, when `leftOut` is not empty, the configuration section shows:
- en: "Incomplete: Bodega can't apply {count, plural, =1{1 step} other{{count} steps}} of this configuration: {steps}."
- es: "Incompleta: Bodega no puede aplicar {count, plural, =1{1 paso} other{{count} pasos}} de esta configuración: {steps}."

`{steps}` is the labels joined with `, `.

**Scenarios:**
- onimusha-way-of-the-sword-demo shows "…1 step of this configuration: HB_TSSHIM_ATOMIC64."
- portal-2 shows no such line.
- `pages_test` keeps every page within its width, in en and es, with the line present.
