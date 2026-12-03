# Tasks · keyboard-accessibility

**Branch:** `feat/keyboard-accessibility`, from `main` after 1.13.0 (`f3c365b`).

## M1 · Names and the tree

- [x] **1.** KA1: dropped (2026-12-02, approved). Three ways were measured with VoiceOver off; none publishes the tree on macOS (`proposal.md`, "Changed in apply"). `main.dart` and `MainFlutterWindow.swift` are unchanged.
- [x] **2.** The probe, in a widget test: the card's "…" `IconButton` with an icon `semanticLabel` gets that text as its node's `label`; a tooltip alone leaves the `label` empty.
  - **Result:** `test/app/semantics_test.dart`: the icon's `semanticLabel` gives the node its `label`; a tooltip alone leaves it empty.
  - **Why the label is enough:** macOS shows a node's `label` as its name, as the sidebar items showed in the user test.
  - **The real confirmation** comes in task 16, with VoiceOver on.
  - **If the label stays empty,** stop and change the spec.
- [x] **3.** `TapTarget` (`app/shared/widgets/tap_target.dart`), and its widget test: one node, its label, the button flag, `selected`, and a tap that calls `onTap`.
  - **Result:** `test/app/semantics_test.dart`.
- [x] **4.** Use `TapTarget` in `side_bar_item`, `view_toggle`, `app_card` (play/stop), `side_bar` (New bottle), `game_card` and `settings_group`.
  - **Result:** Used in `side_bar_item`, `view_toggle`, `app_card`, `side_bar` and `tarball_row`. `game_card` and `settings_group` use `Semantics(button, container)` instead, so their text is still read (`design.md`).
- [x] **5.** `semanticLabel` on every icon-only `IconButton` (KA2's list), from its tooltip's key.
  - **Result:** 8 `IconButton`s.
- [x] **6.** `GradientButton` as its own named node (KA3).
  - **Result:** With its `FocusRing`.
- [x] **7.** KA4: the empty-bottle and setup buttons, with their new ARB keys in en and es.
  - **Result:** `bottleEmptyAddFirst`, `setupChooseEngine`, `setupChooseLibraries`.
- [x] **8.** KA5: the rule in `.claude/rules/widget-standards.md`.
- [x] **9.** `test/support/semantics.dart` `expectNamedTapTargets`, called in `pages_test` for every screen. It fails on the code before tasks 4–6, which is checked once by reverting one of them locally.
  - **Result:** 8 cases, and it failed with the old view toggle put back.

## M2 · Keyboard

- [x] **10.** KA6: `focusColor` in both themes; the outline on `GradientButton` and on the play button; their tests.
  - **Result:** `FocusRing` on both, and the theme's side on the other buttons. `test/app/keyboard_test.dart`.
- [x] **11.** KA7: the route's primary scroll view on Library, the bottle's apps, Games, a game's page, Switch and Settings; Page Down / Home tests on Settings and Library, and a test that a focused search field keeps its keys.
  - **Result:** `PageKeys` for Home and End, which Flutter does not map. Settings, every page's single primary list, a nested `ShellRoute` and a focused field, on macOS, Linux and Windows variants.

## M3 · Dialogs

- [x] **12.** KA8: Add app dismissible except while installing; its tests.
  - **Result:** `test/app/dialogs_test.dart`. Letting it close while installing made 2 tests fail.
- [x] **13.** KA9: the update dialog's Escape as Not now, not while busy; its tests.
  - **Result:** `test/app/update_dialog_test.dart`, through `ShellBody`. Making it not dismissible again made a test fail.
- [x] **14.** KA10 and KA11: `DiscardGuard`, `confirmDiscard` and their ARB keys; the guard in the six dialogs, with their dirty rules; Cancel never asks; a test per dialog.
  - **Result:** 18 tests in `test/app/dialogs_test.dart`, through each dialog's real `show…`. Edit app without its guard made a test fail.

## M4 · Checks

- [x] **15.** `flutter analyze && flutter test && tool/check_layers.sh`; `l10n_parity_test`.
  - **Result:** 2026-12-02: analyze clean, 1188 tests passed, layers OK (the parity test is among them).
- [x] **16.** **On the real app,** the debug build with a temporary `BODEGA_HOME` and **VoiceOver on** (the user turns it on):
  - `agent-device snapshot -i` on the library and the bottle page lists the controls;
  - `audit` shows no app button with a missing name and no ambiguous name on the empty bottle and setup;
  - Tab ×3 captures in Settings show the focus in dark and light;
  - Page Down scrolls Settings;
  - Escape closes Add app, and asks before discarding in Edit app.
  - **Result (2026-12-02, VoiceOver on, debug 1.14.0, temporary home):** every item passed after the fixes below. The bottle page, the empty bottle and setup audit with only the window's three buttons unnamed (`AXCloseButton`, `AXFullScreenButton`, `AXMinimizeButton`). The focus shows in dark and light; Page Down, End and Home scroll Settings; Escape closes Add app; Edit app asks, keeps the text, and discards without saving. Captures in `reviews/2026-12-02-keyboard-accessibility/`.
  - **Fixed, found by it** (`proposal.md`, "Changed in apply"):
    - the sidebar's bottle rows had a name and no tap, so VoiceOver could not open a bottle;
    - the choices of the settings and language menus were static text to macOS;
    - the catalog cards and the bottle's log rows were tappable text with no role;
    - a running app's card was an enabled button with no tap;
    - "Juegos" named both the sidebar item and the bottle's section.
  - **The helper** now also requires a role on every tappable node, and the tap on every enabled button. It failed on each of those until it was fixed.
- [x] **17.** The bump-version skill (`tool/version.sh bump minor` expected), then `tool/version.sh check`.
  - **Result:** 1.13.0 → 1.14.0, check OK.
