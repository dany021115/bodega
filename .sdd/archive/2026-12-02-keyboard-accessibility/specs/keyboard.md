# Spec · keyboard

## KA6 · Focus can be seen

- **The overlay:** `ThemeData.focusColor` is the theme's primary colour at 35% alpha, in light and dark.
- **The other buttons** (filled, text, outlined and icon) have a 2 px `onSurface` side while focused, from their theme.
- **The filled shapes of our own,** whose focus overlay would match their own fill, draw a 2 px outline in `onSurface` while they have keyboard focus: `GradientButton` and the card's play/stop button.

**Scenarios:**
- **A widget test:** the light and dark themes have a `focusColor` with alpha ≥ 0.3 and the primary's hue.
- **A widget test:** after a Tab moves focus to New bottle's Create button, an outline decoration is painted around it. Without focus, none is.
- **A real capture:** after Tab ×3 in Settings, the focused control is visibly marked, in dark and light (`screenshots` in verify).

## KA7 · Page keys scroll the page

**The rule:** with nothing focused, Page Down and Page Up scroll each page's main vertical list by a page, and Home and End go to its start and end. This covers:
- Library;
- a bottle's apps;
- Games;
- a game's page;
- Switch;
- Settings.

The bottle's side panel keeps its own scroll.

**Scenarios:**
- In a widget test of Settings with nothing focused, `PageDown` moves the scroll offset by more than half the viewport, and `Home` puts it back at 0.
- `End` goes to the list's end.
- Inside a nested router, as the app's shell, the keys scroll the page and not a second list beside it.
- A focused text field keeps Home and End for itself. Typing in the Games search is not affected.
