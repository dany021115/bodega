# Spec · apple-design

The app looks like a current macOS app. It replaces the palette and tokens of `ui-refresh`; flows and texts do not change. Linux gets the same Flutter interface, without the native window parts.

- **AD1** Colors are Apple's system colors, light and dark. One accent, system blue: no gradients on controls.
- **AD2** Text follows the macOS text styles: 26 large title, 17 title 2, 13 headline and body, 11 caption, in the system font.
- **AD3** Text on every surface reaches 4.5:1, secondary text included. White on the accent is Apple's own pair (3:1 or more).
- **AD4** Push buttons and segmented controls are capsules of 28 px. The main action is filled with the accent; the rest are not.
- **AD5** The sidebar floats over the window: inset, rounded and without a divider. The selected row is filled with the accent.
- **AD6** Cards are quiet: one neutral surface, the app's own icon as the only color.
- **AD7** The window has a transparent, full-size title bar that shows only its buttons (macOS only). They lie inside the sidebar, 9 px from its edges, folded too, and within the title bar's own height: macOS takes the clicks of a taller one. Pending: a system material behind the sidebar.
- **AD8** The appearance follows the system, light or dark.

- **AD9** Settings, a bottle's settings and an app's editor are groups of rows, as in System Settings: the control at the right, pop-up buttons and small switches.
- **AD10** The panel beside a bottle's apps can be hidden, and stays so, for every bottle.
- **AD11** The list of games is one group of one-line rows, filtered from pop-up buttons; under 560 px a game's chips go below its title.
- **AD12** A bottle's panel is ordered: what it is, what to do with it, its settings by subject (graphics and display, Windows, performance), what it has installed, tools, and last what changes the bottle itself.
- **AD13** The panel beside a bottle's apps takes a third of the page. Its edge can be dragged, down to 300 px for the panel and 340 px for the apps, and the width is remembered; a double click on the edge goes back to a third.
