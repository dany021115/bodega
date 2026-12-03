# Verify · keyboard-accessibility

**Date:** 2026-12-02. **Branch:** `feat/keyboard-accessibility`, from `main` at `f3c365b` (1.13.0). **Version:** 1.14.0+23.

## Checks

```
$ flutter analyze --no-pub
No issues found! (ran in 2.1s)
$ tool/check_layers.sh
Layers OK
$ tool/version.sh check
OK: version 1.14.0 (tag v1.13.0).
$ flutter test --no-pub
00:41 +1193: All tests passed!
```

**The requirement tests,** run with the JSON reporter (`semantics`, `keyboard`, `dialogs`, `update_dialog`, `games_section`, `l10n_parity` and the matching `pages_test` cases): 79 results, all `success`. Each is named under its requirement below.

**The real app:** the debug build of this branch, with VoiceOver on, a temporary `BODEGA_HOME` (one bottle with Portal 2's fake Steam manifest, one empty bottle made with the CLI) and, for setup, an empty home. It was driven by pid with macOS's own `AXPress`, real clicks and keys, and `agent-device`. Captures are in `reviews/2026-12-02-keyboard-accessibility/` (outside the repo).

## Requirements

| Req | Met | Evidence |
|---|---|---|
| KA1 · always-on tree | **Dropped** | Approved in apply; the three measurements are in `proposal.md`, "Changed in apply". F-01 stays open. |
| KA2 · every tappable control has a name | **Yes** | See below. |
| KA3 · read once, in one node | **Yes** | See below. |
| KA4 · repeated names get context | **Yes** | See below. |
| KA5 · the rule | **Yes** | `.claude/rules/widget-standards.md`, Accessibility. |
| KA6 · focus can be seen | **Yes** | See below. |
| KA7 · page keys | **Yes** | See below. |
| KA8 · Escape closes Add app | **Yes** | See below. |
| KA9 · Escape on the update dialog | **Yes** | See below. |
| KA10 · unsaved edits are not lost silently | **Yes** | See below. |
| KA11 · texts | **Yes** | See below. |

### KA2

**Tests:**
```
PASS  app/pages_test.dart: every tappable control is named at {720, 801, 1150, 1921} px ({en, es})   (8 cases)
PASS  app/semantics_test.dart: an IconButton's icon semanticLabel becomes its node's label; a tooltip alone leaves it empty
PASS  app/semantics_test.dart: a sidebar bottle opens when VoiceOver presses it
PASS  app/semantics_test.dart: the choices of the settings and language menus are buttons   (3 variants)
```
The helper requires a label and a role on every node with a tap, and the tap on every enabled button. Each fix of the real check made it fail first.

**Real check, the bottle page:**
```
$ agent-device audit
5 warnings — current screen
@e6-s556885   ambiguous-name  button "Juegos"  Name shared by 2 controls of this role
@e38-s556885  ambiguous-name  button "Juegos"  Name shared by 2 controls of this role
@e43-s556885  missing-name    button  No accessible name
@e44-s556885  missing-name    button  No accessible name
@e45-s556885  missing-name    button  No accessible name
```
- **The three unnamed buttons** are the window's: `AXCloseButton, AXFullScreenButton, AXMinimizeButton`, from System Events.
- **"Juegos"** is KA4's, fixed after this audit (below).

**Real check, the presses VoiceOver makes** (`AXPress`):
- The sidebar's "Botella primera, cerrada" opens the bottle. Before the fix it did nothing.
- The Appearance menu's choices are `AXButton` with `AXPress`. Pressing "Clara" set `flutter.darkTheme` to `0`, and "Automática" removed it.

### KA3

```
PASS  app/semantics_test.dart: a sidebar item is read once, as a selected button (KA3)
PASS  app/semantics_test.dart: TapTarget is one button node, named once, that taps and says when it is selected (KA2, KA3)
PASS  app/semantics_test.dart: GradientButton is its own node, not joined to a dialog's header (KA3)
```
- **The real library** lists `[button] "Biblioteca"`, `[button] "Nueva botella"` and `[button] "Botella primera, cerrada"`, each named once.
- **The games and Wine tools rows** are buttons: `pages_test`'s helper requires a role on every tappable node.

### KA4

```
PASS  app/games_section_test.dart: its header shows Games and is read as the bottle's, not as the sidebar's Games (KA4)
```
**The empty bottle, after the Games fix:**
```
$ agent-device audit
3 warnings — current screen
@e43-s556890  missing-name  button  No accessible name
@e44-s556890  missing-name  button  No accessible name
@e45-s556890  missing-name  button  No accessible name
@e6 [button] "Juegos"
@e19 [button] "Agregar app"
@e23 [button] "Agregar la primera app"
@e38 [button] "Juegos de esta botella"
```
**Setup, on an empty home:**
```
$ agent-device audit
3 warnings — current screen
@e10-s556892  missing-name  button  No accessible name
@e11-s556892  missing-name  button  No accessible name
@e12-s556892  missing-name  button  No accessible name
@e6 [button] "Elegir el archivo del motor…"
@e7 [button] "Elegir el archivo de las librerías…"
```
No `ambiguous-name` on either. The unnamed buttons are the window's three.

### KA5

```
$ grep -nE 'TapTarget|MenuItemButton|role' .claude/rules/widget-standards.md
37:  - Any other tappable (`InkWell`, `GestureDetector`): `TapTarget` (`app/shared/widgets/tap_target.dart`), …
40:  - A `MenuItemButton`'s child is `Semantics(button: true, selected:)`: Flutter gives the item no button fl…
42:- A tappable control has a role: a tap on a node that is not a button, link, switch, checkbox or slider is …
43:- `test/support/semantics.dart`'s `expectNamedTapTargets` checks the label, the role and the tap on every s…
```

### KA6

```
PASS  app/keyboard_test.dart: focus shows in both themes: the accent at 35%, and a 2 px ring on the standard buttons (KA6)
PASS  app/keyboard_test.dart: a filled button shows a ring when Tab reaches it, and a click leaves none (KA6)
```
**Real captures, Settings after Tab:**
- `02-settings-tab3-theme1.png` and `03-settings-tab4-theme1.png`: the ring on "Novedades" and "Buscar ahora", dark.
- `04-settings-language-popup-focus.png`: the language popup filled with the accent, dark.
- `12-light-settings-tab4.png`: the ring on dxmt's "Instalar", light.

### KA7

```
PASS  app/pages_test.dart: Page Down, End and Home scroll Settings with nothing focused   (macOS, Linux, Windows)
PASS  app/pages_test.dart: every page has one list for the page keys (KA7)                (macOS, Linux, Windows)
PASS  app/keyboard_test.dart: the page keys (KA7) scroll the page, not the panel, with nothing focused, inside the shell   (3 variants)
PASS  app/keyboard_test.dart: the page keys (KA7) a focused text field keeps Home and End   (3 variants)
```
**Real captures** `05`–`07`: Page Down reaches the end of Settings, End stays there, and Home goes back to the top.

### KA8

```
PASS  app/dialogs_test.dart: Add app (KA8) Escape closes it with nothing installing
PASS  app/dialogs_test.dart: Add app (KA8) Escape leaves it open while an installer runs
PASS  app/dialogs_test.dart: Add app (KA8) a click outside closes it with nothing installing
PASS  app/dialogs_test.dart: Add app (KA8) a click outside leaves it open while an installer runs
```
**Real captures** `14-add-app-open.png` and `15-add-app-after-escape.png`: the dialog is open, then gone after Escape.

### KA9

```
PASS  app/update_dialog_test.dart: an update found before the shell showed, … (A3, issue #19)   (also: Escape is Not now, dismiss once)
PASS  app/update_dialog_test.dart: Not now and a click outside dismiss once, and nothing closes it while it downloads or installs (KA9)
```
**Not checked on the real app:** no newer release exists to offer.

### KA10

```
PASS  app/dialogs_test.dart: a dialog with typed text (KA10) {Edit app, Run with options, Bottle variables, Report, Rename bottle, Windows user}
      asks before dropping what was typed · closes at once with nothing changed · Cancel never asks      (18 tests)
```
Each test opens the dialog through its real `show…` function. The first one also checks that the repository's save is never called.

**Real, Edit app:**
- `17-edit-app-escape-asks.png`: Tab to the name, type, Escape, and "¿Descartar los cambios?" shows with "Seguir editando" focused.
- **Discard** closed it, and `bottles/primera/settings.json` still had `"programs": {}`.
- `18-edit-app-discarded.png`: the card still reads "Portal 2".

### KA11

```
discardTitle           en=Discard changes? | es=¿Descartar los cambios?
discardBody            en=What you typed here is not saved. | es=Lo que escribiste aquí no se guarda.
discardConfirm         en=Discard | es=Descartar
discardKeep            en=Keep editing | es=Seguir editando
bottleEmptyAddFirst    en=Add the first app | es=Agregar la primera app
setupChooseEngine      en=Choose the engine file… | es=Elegir el archivo del motor…
setupChooseLibraries   en=Choose the libraries file… | es=Elegir el archivo de las librerías…
gamesSectionName       en=Games in this bottle | es=Juegos de esta botella
PASS  l10n_parity_test.dart: the real ARBs hold the same messages / describe every message and placeholder / translate every message
```

## Deviations from the design, all recorded in `design.md` or `proposal.md`

- **`game_card` and `settings_group`** use `Semantics(button, container)`, not `TapTarget`: `excludeSemantics` would drop the text they show.
- **The app card and row** no longer read their "64 bits" and graphics facts, only the title. Their name is read once.
- **Page keys:** each page's main list is `primary` on its route's controller, and `PageKeys` adds Home and End, which Flutter does not map.
- **The update dialog** needs no flag: every pop sends `dismiss`, once.
- **Found by the real check and fixed:**
  - the sidebar's bottle rows;
  - the menus' choices;
  - the catalog cards and the bottle's log rows;
  - a running app's card;
  - the repeated "Juegos".

## Open, out of this change

- **F-01, no tree without VoiceOver:** a Flutter 3.47 limitation (KA1).
- **Text fields have no name for macOS:** `AXTextField` with no title, description, placeholder or value, focused or not, whatever their `Semantics` label. A Flutter limitation.
- **"Failed to update ui::AXTree … will not be in the tree":** it shows now and then, for example when a menu opens. The 1.13.0 debug build logged 142 during the user test, so it predates this change.
- **agent-device's `press` misses the choices of an open menu,** which macOS's `AXPress` presses: the tool's limit.
- **Once, two clicks into Edit app's name field took no keys.** It did not happen again in a fresh session, where the same click placed the caret and the letter went in.

## Left as it was

- **The user's preferences:** exported before and compared after. Two AppKit panel frames that the session had changed were written back, and the final diff is empty.
- **The installed Bodega,** opened by mistake by `agent-device open`, was quit 19 seconds later: it had no child process, and its preferences were unchanged.
- **`pubspec.lock`:** unchanged.
