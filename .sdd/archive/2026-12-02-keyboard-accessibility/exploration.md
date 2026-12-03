# Exploration · keyboard-accessibility

## The problem

**Source:** the 2026-12-02 user test of 1.13.0 (`../reviews/2026-12-02-user-test/report.md`, outside the repo). It found that Bodega is opaque to assistive technology and awkward from the keyboard:

| Finding | What the test saw |
|---|---|
| F-01 (high) | With VoiceOver off, the app exposes **0** accessibility nodes (native backend), and XCTest sees only the menu bar. With VoiceOver on, 12–44 nodes appear. |
| F-02 (medium) | Icon-only controls have no name. Sidebar items read twice ("Biblioteca\nBiblioteca"). Some rows are exposed as text, not buttons. The New bottle "Create" node also holds the dialog's title and subtitle. |
| F-03 (medium) | Tab moves focus, but no control ever shows it. Page Up/Down do not scroll. |
| F-07 (medium) | Escape does not close Add app, though it closes New bottle and Edit app. |
| F-08 (medium) | Escape (or a click outside) closes Edit app and silently drops what was typed. |

**Who it hurts:**
- VoiceOver, Voice Control and Switch Control users;
- keyboard users;
- every automated UI tool: the user test needed VoiceOver on to drive the app at all.

## Causes found in the code

### F-01 · the semantics tree exists only on demand

- `apps/bodega/lib/main.dart:28-30`: `WidgetsFlutterBinding.ensureInitialized()` and `runApp`. Nothing asks for semantics.
- Flutter builds its semantics tree only when the platform says an assistive client is on, which on macOS is VoiceOver. No `SemanticsBinding.instance.ensureSemantics()` anywhere in `lib/`.
- **Consequence:** Voice Control, Switch Control, accessibility inspectors and test tools see nothing unless VoiceOver also runs.

### F-02 · names, duplicates, rows, merges

**The project rule is part of the cause.** `.claude/rules/widget-standards.md:35` says "`tooltip` on icon-only buttons", and on macOS the tooltip does not become the control's accessible name.
- **The evidence:** the app card's "…" is an `IconButton` with `tooltip: l10n.appOptions(title)` (`app/shared/widgets/app_card.dart:262-266`), and the audit still listed it as a button with no name.
- **What I take from it:** Flutter's macOS bridge likely puts the tooltip in AXHelp, not in the name. Not confirmed in the engine source, which is not in the SDK. A one-widget probe in apply confirms it.

| Control | Code | Why it has no name, or the wrong one |
|---|---|---|
| Grid/list toggle | `app/shared/widgets/view_toggle.dart:23-35` | `Tooltip` + `Semantics(button: true)` with no `label` |
| Play button on a card | `app/shared/widgets/app_card.dart:228-246` | `Tooltip` + `InkWell`, no `Semantics` |
| "…" on a card | `app_card.dart:258-266` | `IconButton` with `tooltip` only |
| Bottle panel toggle | `app/presentation/bottles/bottle_detail_page.dart:309` | `IconButton` with `tooltip` only |
| Rename pencil | `app/presentation/bottles/widgets/bottle_column.dart:186` | `IconButton` with `tooltip` only |
| Dialog close × | `new_bottle_dialog.dart:134`, `add_app_dialog.dart:204`, `bottle_column.dart:753` | `IconButton` with `tooltip` only |
| Sidebar items read twice | `app/shared/widgets/side_bar_item.dart:49-63` | `Semantics(label: label)` around a child that also shows `Text(label)`, with no `excludeSemantics` |
| Sidebar "Nueva botella" as text | `app/shared/widgets/side_bar.dart:145-152` | `Tooltip` + `InkWell`, no `Semantics(button: true)` |
| Games list rows as text | `app/presentation/games/widgets/game_card.dart:33` | `InkWell` without `Semantics(button: true)` |
| Wine tools rows (and other tappable setting rows) as text | `app/shared/widgets/settings_group.dart:142` | `InkWell(onTap:)` without button semantics |
| Create merged with the dialog header | `app/shared/widgets/gradient_button.dart:26-28` | `Semantics(button: true, enabled:)` without `container: true`, so it joins the nearest boundary with the title and subtitle |

**Also seen, outside Flutter:**
- **The window's three standard buttons** are listed without a name. They are native AppKit controls, and the title bar is drawn by Flutter's window setup (`macos/Runner/MainFlutterWindow.swift`). Not examined further.
- **Two controls share a name:** "Agregar app" in the bottle header and in its empty state, and the two "Elegir archivo…" of the engine setup. The audit flags this as ambiguous.

### F-03 · focus that cannot be seen, pages that do not scroll

**Focus:**
- `apps/bodega/lib/device/theme/theme.dart:65` styles only the text fields' `focusedBorder`. No `focusColor`, and no focus overlay for buttons.
- Flutter's default `focusColor` is white or black at 12% (`material/theme_data.dart:467`), which is invisible on Bodega's dark surfaces.
- The custom controls (`InkWell` in `side_bar_item`, `view_toggle`, `gradient_button`, `game_card`, `settings_group`, `app_card`) only paint that default overlay.

**Page Up/Down:** Flutter maps them to `ScrollIntent` by default (`widgets/app.dart:1297-1380`). The action runs only when the focused widget is inside a `Scrollable`, or through a `PrimaryScrollController` that, on desktop, scroll views do not use by default. With nothing focused on a page such as Settings, the keys do nothing.

### F-07 · Escape and Add app

- **Flutter's rule:** Escape dismisses a dialog only when its route is `barrierDismissible` (`widgets/routes.dart:975-989`, `_DismissModalAction.isEnabled`).
- **Add app** passes `barrierDismissible: false` (`app/presentation/add_app/add_app_dialog.dart:37-39`), with the comment "An installer may be running: only the dialog's own buttons close it". So Escape never works there, even with nothing running.
- **New bottle** solves the same need with `PopScope(canPop: !busy)` (`app/presentation/bottles/new_bottle_dialog.dart:88-90`).
- **The update dialog** is also `barrierDismissible: false` (`app/shared/widgets/shell_body.dart:45-48`). It has its own "Not now".

### F-08 · edits lost on Escape or a click outside

Six dialogs take typed text, and none of them guards it (no `PopScope`):

| Dialog | File | Fields |
|---|---|---|
| Edit app | `app/presentation/library/widgets/edit_app_dialog.dart:20-31` | 3 (name, arguments, variables) |
| Run with options | `app/presentation/bottles/widgets/run_options_dialog.dart` | 4 |
| Bottle variables | `app/presentation/bottles/widgets/bottle_env_dialog.dart` | 1 (multi-line) |
| Report | `app/presentation/bottles/widgets/report_dialog.dart` | 1 (free text) |
| Rename bottle | `app/presentation/bottles/widgets/rename_bottle_dialog.dart` | 1 |
| Windows user | `app/presentation/bottles/widgets/windows_user_dialog.dart` | 1 |

## How it can be checked

**Flutter's own guideline will not catch F-02.** `flutter_test`'s `labeledTapTargetGuideline` accepts a tooltip as the label (`flutter_test/src/accessibility.dart:264`), which is exactly what fails on macOS. A check of our own is needed: every node with a tap action has a non-empty `label`.

- **Where it can run:** it can walk `pages_test.dart`'s screens, 66 tests that already render every page at every width in en and es.
- **The real check:** `agent-device snapshot -i` and `audit` on the debug build, **with VoiceOver off**. They should see the controls (F-01) and no unnamed buttons (F-02). For F-03, Tab captures should show focus.

## Project rules that bound it

- **Every text from the ARBs**, in en and es. Names for icon-only controls are text the user hears: new keys, or the tooltip's existing key.
- **Layers:** all of it is in `app/` and `device/theme`; `tool/check_layers.sh` keeps it so.
- **`widget-standards.md` must change** with the code. Its rule causes F-02.
- **Agents run Wine only headless:** the checks above need no Wine.

## Open questions for propose

1. **F-01:** turn the semantics tree on always (`ensureSemantics()` at start)? It costs a little work per frame on a desktop app, and every assistive and test tool gains. **Lean: yes.**
2. **Names:** one shared way to label icon-only controls (a small widget that sets `Semantics(label:)` and `Tooltip` from one string), and change the rule to "an accessible label, and the tooltip from the same text". **Lean: yes.**
3. **Focus:** a theme-level focus colour strong enough on both themes (the accent at about 35–40%), plus a 2 px outline on the custom controls? **Lean:** theme colour first, outline only where the overlay does not show.
4. **Page Up/Down:** make each page's main scroll view the primary one on desktop, so the keys scroll it with nothing focused. **Lean: yes.**
5. **Add app and Escape:** allow Escape, and a click outside, when nothing is installing (`PopScope(canPop: !busy)`, as New bottle does)? And should the update dialog's Escape mean "Not now", except while downloading? **Lean: yes to both.**
6. **Lost edits:** guard all six dialogs with one shared "discard changes?" confirmation, only when something changed? Or only the four with more than one word of typing (Edit app, Run with options, Bottle variables, Report)? **Lean: all six,** since the helper is the same.
7. **Repeated names** ("Agregar app" ×2, "Elegir archivo…" ×2): give each its context ("Agregar app a primera", "Elegir el archivo del motor…")? **Lean: yes;** it is cheap.
8. **The window's standard buttons:** out of scope, unless the proposal finds a one-line fix in `MainFlutterWindow.swift`.
