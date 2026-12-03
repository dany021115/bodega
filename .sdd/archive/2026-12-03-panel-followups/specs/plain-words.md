# PW: plain words for a newcomer

## PW1: "Bottle" is explained where it first appears

`bottleExplained`, "A bottle is a mini Windows for your games: each has its own settings, and you can have several.", shows:
- under the empty Library's message;
- as the New bottle dialog's subtitle.

- *Scenario:* widget tests find the text in both places.

## PW2: "Engine" is explained where it is chosen

Under New bottle's engine choice:
- `engineExplained` replaces `newBottleNativeHint`;
- the false "A bottle keeps its engine" is gone;
- the line says a bottle can move to the other engine later;
- the dxvk/D3DMetal note stays.

- *Scenario:* `newBottleNativeHint`'s old text is in neither ARB.

## PW3: "Graphics" is explained where it is picked

`graphicsExplained` shows under the Graphics picker in:
- the New bottle dialog;
- the bottle's Settings;
- the edit app dialog;
- the run options dialog.

The catalog's sync line gets `catalogSyncExplained`.

## PW4: Every backend code has a plain name

`backendPlainText` maps `wine`, `dxmt`, `dxvk`, `dxvk9`, `d3dmetal` and `mtld3d` to ARB text. Wherever a picker, a line or the bottle's facts show a code, they show `code · plain name`. A game's backend chip keeps the code and shows the plain name as its tooltip, so a game's card stays small (AD11). An unknown code shows alone.

`dxvk`'s plain name is "DirectX on Vulkan", with no version: on the Mac it is DirectX 10 and 11, on Linux 8 to 12 (DXVK with vkd3d-proton).

- *Scenario:* a text test checks all six in en and es, and the default.
- *Scenario:* `pages_test` → no overflow at 720 px in either language.

## PW5: Expert settings are folded away

In the bottle's Settings, AVX, DLSS, Metal 4, async shaders and sync sit in an **Advanced** `CollapsibleSection`. It is collapsed by default, and its state is remembered.

- *Scenario:* a widget test → collapsed at first, with "Advanced AVX" not shown; it opens on tap.
- *Scenario:* the existing DLSS, Metal 4, AVX and msync tests pass once it is opened.

## PW6: Project rules

- Each new key is in both ARBs, with an `@key` description.
- `l10n_parity_test` passes; new technical words are added to `_sameInBothLanguages` only when they are the same in Spanish.
- Every new tappable is named (`expectNamedTapTargets`).
- `pages_test` passes at all widths, en/es.
