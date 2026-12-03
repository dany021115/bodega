# Design · keyboard-accessibility

## Always-on semantics (dropped)

**Dropped in apply:** none of the three ways works on macOS (`proposal.md`, "Changed in apply"). `main.dart` is unchanged.

## `TapTarget` (app/shared/widgets/tap_target.dart)

One widget for every custom tappable that is not an `IconButton`:

```dart
/// KA2: one button node with [label], the tap and [selected]; the tooltip says
/// the same text, without adding a second name.
class TapTarget extends StatelessWidget {
  const TapTarget({required this.label, required this.onTap, required this.child,
      this.selected, this.tooltip = true, super.key});
  // Semantics(container: true, button: true, selected:, label:, onTap:,
  //   excludeSemantics: true,
  //   child: Tooltip(message: tooltip ? label : '', excludeFromSemantics: true,
  //     child: child))
}
```

**`excludeSemantics: true`** drops the child's own text and icon labels: that is what stops "Biblioteca\nBiblioteca". The tap then comes from the `Semantics` itself (`onTap`), and `InkWell` keeps the mouse and keyboard tap.

**Where it replaces today's wrapping:**
- `side_bar_item.dart`, where `Semantics(label:)` + `Tooltip` become `TapTarget`;
- `view_toggle.dart`;
- `app_card.dart` (play/stop);
- `side_bar.dart` (New bottle);
- `tarball_row.dart` (the setup's two buttons, with `chooseLabel`).

**Not `game_card.dart` nor `settings_group.dart`** (changed in apply): `excludeSemantics` would drop the text they show. They use `Semantics(button: true, container: true)`, so their whole text is read.

**`app_card.dart` and `app_row.dart`** had a label over a child with the same text: they set `excludeSemantics: true` on the labelled node, and `excludeFromSemantics: true` on their mouse-only `GestureDetector`. With it the card no longer reads its "64 bits" and graphics facts.

## `IconButton`s

They keep `tooltip:` and add `semanticLabel:` to their `Icon`, from the same l10n string. `IconButton` merges its icon's label into its own button node, so the node gets a name. The list is in `specs/semantics.md` (KA2).

## `GradientButton`

`Semantics(container: true, button: true, enabled:, label: label, excludeSemantics: true, onTap: enabled ? onPressed : null)`. It is its own node, named once.

## Focus

**The theme:** `ThemeData(focusColor: colors.primary.withValues(alpha: 0.35))` in `device/theme/theme.dart`, for both brightnesses.

**`GradientButton` and the play button** are wrapped in `FocusRing` (`app/shared/widgets/focus_ring.dart`), which paints a `Border.all(width: 2, color: colors.onSurface)` over them while focused. It follows `FocusManager`'s highlight mode and shows only in `FocusHighlightMode.traditional`, so a mouse click does not leave one.

**The other buttons** (filled, text, outlined, icon) get the same 2 px side from their theme's `side` in the focused state.

## Page keys

**The approach** (changed in apply): each page's main vertical list is `primary: true`, on the controller its route already has. No `PrimaryScrollController` of its own is needed.

- **Page Up and Page Down:** Flutter's default `ScrollIntent` shortcuts find the list through the primary controller when nothing is focused.
- **Home and End:** Flutter has no default shortcut for them. `PageKeys` (`app/shared/widgets/page_keys.dart`), around the whole app in `main.dart`'s builder, adds both. It scrolls the list with focus inside it or, with nothing focused, the primary one, and only when that controller has exactly one position. It is off inside a text field.
- **One primary list per page:** the bottle's side panel is not primary. A test checks that every page, narrow and wide, has exactly one position.

**The pages:** Library, a bottle's apps grid, Games, a game's page, Switch and Settings. Each is checked with a `sendKeyEvent(LogicalKeyboardKey.pageDown)` test.

## Escape on Add app and the update dialog

**Add app:**
- `showAddAppDialog`: `barrierDismissible: true`.
- `AddAppDialog`'s root: `PopScope(canPop: !busy)`, with the `busy` its `BlocConsumer` already computes.

**The update dialog:**
- `_showUpdate`: `barrierDismissible: true`.
- `UpdateDialog`: `PopScope(canPop: !state.isBusy, onPopInvokedWithResult: (didPop, _) { if (didPop) bloc.add(const UpdateEvent.dismiss()); })`.
- The "Not now" button only pops. The pop sends `dismiss`, once, whichever way it closed (changed in apply: no flag needed).

## Discard guard (app/shared/widgets/discard_guard.dart)

```dart
/// KA10: closes the dialog only after the user agrees to drop [dirty] edits.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({required this.dirty, required this.child, super.key});
  final bool dirty;
  // PopScope(canPop: !dirty, onPopInvokedWithResult: (didPop, _) async {
  //   if (didPop) return;
  //   if (await confirmDiscard(context) && context.mounted) Navigator.of(context).pop();
  // }, child: child)
}

Future<bool> confirmDiscard(BuildContext context); // AlertDialog: Discard / Keep editing
```

**Cancel never asks** (KA10). `Navigator.pop` does not consult `PopScope`, unlike Escape and the barrier (`maybePop`), so each dialog's Cancel and Save need no change.

**Dirty** is computed per dialog from its controllers, or from its bloc's start values, against what it opened with:
- **Edit app and Run with options:** the bloc's state against the state before the user's first edit, both without the saving or running flags and the error. While it saves or launches, nothing is dirty, because the dialog closes by itself then;
- **Bottle variables, Report, Rename, Windows user:** their one controller.

## Tests

**`test/support/semantics.dart`:** `expectNamedTapTargets(WidgetTester)` walks every render view's semantics tree. For every node whose data has `SemanticsAction.tap`, it expects a non-empty `label` and a role; for every enabled button, the tap (the last two added in apply). It names the node in the failure. `pages_test`'s screen loop calls it after each pump, with `tester.ensureSemantics()`.

**Menus** (added in apply): a `MenuItemButton`'s child is `Semantics(button: true, selected:)`, because Flutter gives the item no button flag. A `Semantics` around the `MenuItemButton` never reaches the item's node.

**The other widget tests:**
- Escape on Add app (form and installing);
- the update dialog (available and downloading);
- the guard for each of the six dialogs;
- the page keys on Settings;
- the focus outline on `GradientButton`.

**The real check, in verify:** the debug build with **VoiceOver on**: `agent-device snapshot -i` and `audit`, and Tab captures.
