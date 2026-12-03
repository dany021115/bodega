# Spec · semantics

## KA1 · Always on (dropped)

**Dropped in apply (2026-12-02):** Flutter's macOS embedder publishes the tree only while VoiceOver runs. The measurements are in `proposal.md`, "Changed in apply".

## KA2 · Every tappable control has a name

**The rule:** every semantics node with a tap action has a non-empty `label` in the app's language, and a role (button, link, switch, checkbox or slider). A tooltip alone is not a name; a tap without a role is static text to macOS. Every enabled button has the tap action (added in apply).
- **Icon-only `IconButton`s:** the icon's `semanticLabel` and the `tooltip` share one ARB text.
- **Custom tappables:** they use `TapTarget`.

**The list:**
- the grid/list toggle;
- the card's play/stop and "…";
- the bottle panel toggle;
- the rename pencil;
- the dialogs' close ×;
- the sidebar items and New bottle;
- game rows;
- tappable setting rows (Wine tools among them);
- added in apply: the sidebar's bottle rows, the choices of the settings and language menus, the catalog cards and the bottle's log rows.

**Scenarios:**
- **The test helper** passes on every screen `pages_test` renders, in en and es, at every width: it walks the tree and requires a `label` on each node with a tap action.
- **The real check:** with **VoiceOver on** (the only state in which macOS gets the tree), `agent-device audit` on the bottle page lists no `missing-name` button of the app. The window's own three buttons may remain.

## KA3 · Read once, in one node

- **A sidebar item's name is read once:** "Biblioteca", not "Biblioteca\nBiblioteca".
- **`GradientButton` is its own node.** New bottle's Create button is a node named "Crear botella", separate from the dialog's title and subtitle.
- **Rows that open something are buttons:** the games list rows and the Wine tools rows have the button flag, not text.

**Scenarios:**
- In a widget test, the semantics of the sidebar item "Biblioteca" have `label == 'Biblioteca'` and the button flag.
- In New bottle, the node with the tap action for Create has `label == l10n.newBottleCreate`, and no other text.

## KA4 · Repeated names get context

- **The bottle's empty-state button** reads "Agregar la primera app" / "Add the first app". The header keeps "Agregar app".
- **The engine setup's buttons** read "Elegir el archivo del motor…" / "Choose the engine file…" and "Elegir el archivo de las librerías…" / "Choose the libraries file…".

- **The bottle's Games section** reads "Juegos de esta botella" / "Games in this bottle", and shows "Juegos" (added in apply).

**Scenario:** `agent-device audit` reports no `ambiguous-name` on the empty bottle page or on the setup page.

## KA5 · The rule

`.claude/rules/widget-standards.md`, Accessibility: "`tooltip` on icon-only buttons" becomes:
- an accessible label on every icon-only or custom tappable control;
- for an `IconButton`, the icon's `semanticLabel`;
- for any other tappable, `TapTarget`;
- with the tooltip from the same text.
