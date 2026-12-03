# Proposal · keyboard-accessibility

## Why

The 2026-12-02 user test of 1.13.0 found Bodega opaque to assistive technology and awkward from the keyboard (`exploration.md`):
- no accessibility tree without VoiceOver (F-01);
- unnamed, repeated and merged controls (F-02);
- invisible focus, and pages that do not scroll from the keyboard (F-03);
- Escape that does not close Add app (F-07);
- edits silently lost on Escape (F-08).

It hurts VoiceOver, Voice Control, Switch Control and keyboard users. It also blinds every automated UI check, since the test itself needed VoiceOver on.

## The user's decisions (2026-12-02, "si" to the eight leanings in `exploration.md`)

1. ~~The semantics tree is always on.~~ **Dropped in apply (2026-12-02, approved by the user):** it cannot be done from Bodega on macOS. See "Changed in apply" below.
2. One shared way to name icon-only controls. The project rule changes from "`tooltip` on icon-only buttons" to an accessible label, with the tooltip from the same text.
3. A visible focus: the accent colour in both themes, plus an outline only where the overlay cannot show.
4. Page Up/Down scroll a page with nothing focused.
5. Escape, and a click outside, close Add app when nothing is installing. Escape on the update dialog means "Not now" when nothing is downloading or installing.
6. All six dialogs that take typed text ask before discarding changes, and only when something changed.
7. Repeated names get their context.
8. The window's standard buttons are out of scope, unless the fix is one line.

## What

**2. Names:**
- **`IconButton`s** keep their `tooltip` and give their `Icon` the same text as `semanticLabel`.
- **Custom tappables** (`InkWell` and `GestureDetector` controls) go through one small shared widget, `TapTarget`, which makes a single button node with a label, the tap action and an optional selected state, and the tooltip from the same text. They are:
  - the view toggle;
  - the card's play button;
  - the sidebar items and its New bottle;
  - game rows;
  - tappable setting rows.
- **`GradientButton`** becomes its own semantics node (`container: true`), so it no longer merges with a dialog's header.
- **The sidebar item** no longer reads its label twice.
- **`widget-standards.md`** says the new rule.

**3. Focus:**
- `ThemeData.focusColor` is the accent at about 35% in both themes.
- The filled buttons, whose overlay matches their own colour, show a 2 px outline when focused from the keyboard: `GradientButton` and the card's play button.

**4. Page keys:** each page's main vertical scroll view is its route's primary one, so Page Up/Down scroll it with nothing focused. Home and End come from `PageKeys`, since Flutter does not map them (found in apply).

**5. Escape:**
- **Add app** is `barrierDismissible`, with `PopScope(canPop: step != installing)`, as New bottle does.
- **The update dialog** is `barrierDismissible`, with `PopScope(canPop: !isBusy)`. A pop from Escape or a click outside sends `UpdateEvent.dismiss()`, as "Not now" does.

**6. Lost edits:** one shared confirmation, "Discard changes?", with "Discard" and "Keep editing". Each of the six dialogs guards with it through `PopScope`, only when a field differs from what it opened with: Edit app, Run with options, Bottle variables, Report, Rename bottle and Windows user.

**7. Repeated names:**
- the bottle's empty-state button reads "Add the first app" ("Agregar la primera app");
- the engine setup's two buttons read "Choose the engine file…" and "Choose the libraries file…".

**8. Checks:**
- **A test helper** walks the semantics tree and requires a non-empty `label` on every node with a tap action. A tooltip alone does not count, unlike `flutter_test`'s `labeledTapTargetGuideline`. It runs on `pages_test`'s screens.
- **Widget tests** cover Escape, the discard guard and the page keys.
- **The real check** is `agent-device snapshot -i` and `audit` on the debug build, ~~with VoiceOver off~~ **with VoiceOver on** (see "Changed in apply").

## Impact

**Files:**
- `device/theme/theme.dart`;
- `app/shared/widgets/`: `side_bar_item`, `side_bar`, `view_toggle`, `gradient_button`, `app_card`, `settings_group`, a new `tap_target.dart` and a new `discard_guard.dart`;
- `app/presentation/`:
  - the games list row (`game_card`);
  - `bottle_detail_page`, `bottle_column`, `new_bottle_dialog`, `add_app_dialog`;
  - the six text dialogs;
  - the setup page;
- `app/shared/widgets/shell_body.dart` and `update_dialog.dart`;
- the two ARBs, `.claude/rules/widget-standards.md`, and tests.

**Engine:** no change.

**Version:** run the bump-version skill in apply. New behaviour, the confirmations and the keys, so expect a minor bump (1.14.0).

**Risk:**
- **Making Add app dismissible** could lose an unfinished form by a click outside. The discard guard covers only the six text dialogs, so Add app's form is not guarded. It has one title field, filled from the exe's name.

## Changed in apply (2026-12-02)

**KA1 (always-on semantics) is dropped, approved by the user.** Each attempt was measured with VoiceOver off, reading the debug process's tree through the AX API (`AXUIElementCreateApplication`):

1. **`SemanticsBinding.instance.ensureSemantics()` in `main.dart`:** the app exposes only its menu bar and two empty groups.
2. **Setting `AXEnhancedUserInterface` or `AXManualAccessibility` on the app from outside:** refused, with `kAXErrorNotImplemented` / `kAXErrorAttributeUnsupported`.
3. **Setting the engine's private `semanticsEnabled` to true** from `MainFlutterWindow.swift` (KVC, two seconds after start): the engine reports `1`, and the window still exposes nothing.

**Conclusion:** Flutter 3.47's macOS embedder publishes its tree only while VoiceOver runs. The code change was reverted.

**Found by the real check, with VoiceOver on (task 16), and fixed:**
- **A label without its tap.** The sidebar's bottle row wrapped its `InkWell` in `Semantics(excludeSemantics: true)` with no `onTap`, so it had a name and nothing to press.
- **Menu choices without a role.** Flutter's `MenuItemButton` has no button flag, so macOS showed the choices of `SettingsPopup` and the language menu as static text. Their child is now `Semantics(button: true, selected:)`.
- **Tappable text.** The catalog cards and the bottle's log rows had a tap and no role. They are buttons now.
- **A running app's card** was an enabled button with no tap; it is read as dimmed while it runs.
- **"Juegos"** named both the sidebar item and the bottle's Games section. The section is read as "Juegos de esta botella" / "Games in this bottle" (`gamesSectionName`).
- **The test helper** missed all of these, because it only required a label on nodes with a tap. It now also requires a role on them, and the tap on every enabled button.

**Seen and left open:**
- **Text fields have no name for macOS.** Flutter 3.47's macOS embedder publishes them as `AXTextField` with no title, description, placeholder or value, focused or not, whatever `Semantics` label they have. A Flutter limitation, out of this change.
- **The accessibility bridge sometimes fails to update** ("Failed to update ui::AXTree … will not be in the tree"), for example when a menu opens. The 1.13.0 debug build logged 142 of them during the user test, so it predates this change.
- **agent-device's `press` misses a menu's choices**, which macOS's own `AXPress` presses: a limitation of the tool, not of the app.

**What remains:**
- Every fix here still serves VoiceOver users, who are the ones who get the tree.
- The real checks run with VoiceOver on, as the user test did.
- **F-01 stays open** as a Flutter limitation.

## Out of scope

- The window's standard buttons (unless a one-line fix appears).
- The other user-test findings: the name rule (F-05), dead ends (F-16), menus (F-17), compact sidebar (F-19) and the rest. They have their own changes.
- A full VoiceOver reading-order audit of every screen.
- Contrast fixes beyond focus (F-30).
