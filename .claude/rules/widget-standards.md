---
paths:
  - "apps/bodega/lib/app/presentation/**/*.dart"
  - "apps/bodega/lib/app/shared/widgets/**/*.dart"
---

# Widget Standards

## Structure
- One widget per file in `widgets/`
- Pages read their BLoC; shared pieces go in `app/shared/widgets/`
- If a page provides its own BLoC, split it into `XPage` (provider) and `XView`, so that tests can render the view

## Project Widgets
- `CustomLoading`, never a raw progress indicator
- `EmptyState` for empty sections
- `StatusChip` for states
- `AppIcon` for an app's logo or initial
- `confirm()` before anything that closes or deletes: name the bottle, and say what is lost
- `AppToast` for messages that pass; `SelectableText` for errors worth copying, plus `CopyDetailsButton` when the error has a `detail`
- `AppCard`, `AppRow`, `ViewToggle`, `GradientButton` are the shared pieces of the new UI, and `AppGradient` holds the gradients

## Design Tokens
- Text: `AppTextStyle(context)`. Never hardcode a `fontFamily`: `null` is SF Pro
- Spacing: `AppSpacing`. Radius: `AppRadius`
- Color: `Theme.of(context).colorScheme`, or `AppColor` for catalog states and brands. Never `Colors.x` for UI

## Layout
- The window goes down to 720×480, so the content can be 652 px wide
- From `DESKTOP` (801 px): sidebar with text, and two columns in the catalog. Below: icons, and one column
- No fixed heights for what holds text: let it size itself, or scroll it

## Accessibility
- `Semantics(liveRegion: true)` on progress and other text that changes by itself
- Every tappable control has an accessible **label**. On macOS the label is the control's name; a tooltip is only help, and a control with just a tooltip is read as an unnamed button.
  - An icon-only `IconButton`: `tooltip` and the icon's `semanticLabel`, both from the same ARB text.
  - Any other tappable (`InkWell`, `GestureDetector`): `TapTarget` (`app/shared/widgets/tap_target.dart`), which names it once and repeats the label as its tooltip.
  - A row whose text already names it: `Semantics(button: true, container: true)` around it.
  - A widget whose `Semantics` sets a `label` over a child that shows that same text uses `excludeSemantics: true`, so the name is read once. It then drops the child's tap too: give the `Semantics` its own `onTap`.
  - A `MenuItemButton`'s child is `Semantics(button: true, selected:)`: Flutter gives the item no button flag, and macOS shows it as static text. A `Semantics` around the `MenuItemButton` does not reach it.
  - A `Card` makes a node of its own: a `Semantics(button: true)` goes inside it, around the `InkWell`.
- A tappable control has a role: a tap on a node that is not a button, link, switch, checkbox or slider is static text to macOS.
- `test/support/semantics.dart`'s `expectNamedTapTargets` checks the label, the role and the tap on every screen of `pages_test`. `flutter_test`'s `labeledTapTargetGuideline` accepts a tooltip, so it does not catch this.
- On macOS, Flutter publishes the tree only while VoiceOver runs: check the app with VoiceOver on.
- `ExcludeSemantics` on decorative icons
