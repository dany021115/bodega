# landing: tasks

- [x] T0 Worktree `../landing` on the branch `feat/landing`, from `origin/main` (`e90ab53`).
- [x] T1 Repo rules (LP8):
  - `.claude/CLAUDE.md`: Language, Repo and Commands;
  - AGENTS.md: the docs-only list;
  - `tool/version.sh`: the `check` exclusions;
  - the README: the website line.
  - Found in apply: editing `tool/version.sh` is itself a product change, so this delivery raises
    PATCH once, to 1.21.1 (the user's choice; spec LP8 amended).
  - Checked with the exclusion regex on a list of paths:
    - site files, the test, the workflow and the generator pass;
    - `apps/bodega/lib/main.dart`, `tool/version.sh`, `.github/workflows/test.yml` and an
      `apps/bodega/test/site_other.dart` still count.
- [x] T2 `site/release.mjs` (LP2), then `tool/site_test.mjs` with the release-pick tests: 3 pass.
  Without the `vX.Y.Z` filter, 2 of the 3 fail.
- [x] T3 `site/index.html` and `site/style.css` (LP1, LP6).
  - `img/icon.png` (256 px) and `img/favicon.png` (64 px) are made from `app_icon_1024.png` with
    `sips`.
  - Two colors differ from `color.dart` for WCAG AA, noted in the CSS:
    - the buttons use `#0071E3`, since white on `#0A84FF` is 3.7:1;
    - light-theme links use `#0066CC`, since `#007AFF` on white is 4.0:1.
- [x] T4 `site/main.js` (LP2, LP3). An iPad's Safari reports "Macintosh", so a Mac with a touch
  screen gets the plain "Download".
- [x] T5 `site/es.json` (LP3): 61 entries.
  - The app's words come from `app_es.arb`: Nueva botella, Agregar app, Populares, Biblioteca,
    Ajustes.
  - macOS's own words: Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente.
  - The lede says "runs" / "ejecuta", not "plays" / "juega", which in Spanish read "juega
    juegos".
- [x] T6 The generator, `apps/bodega/test/site_screenshots_test.dart`: 8 PNGs, 3.8 MB for the
  whole site.
  - It loads SF under every family name the theme may ask for, plus `FlutterTest`.
  - The app's button style names no font, which in the app means SF but in a test means the test
    font, so the generator's copy of the dark theme names SF for buttons.
  - The third view became `bottle` (spec LP4 amended): the DirectX label is on the bottle's page
    and in the library, not in a game's options.
  - Without the variable all 8 are skipped, and the images keep their timestamps. No `.ttf` or
    `.otf` file is in the change.
- [x] T7 `tool/site_test.mjs`, the rest: 11 tests pass. Each deliberate break fails its test:
  - a missing Spanish key fails LP3;
  - a Google Fonts `<link>` fails both LP5 URL tests;
  - a link in the Switch text fails the LP5 Switch test;
  - an image without its `alt` fails LP3 and LP4/LP6;
  - "Rosetta" in the hero fails LP1;
  - "893 games" fails LP1.

  Spec LP6 amended: the header icon is decorative, with an empty `alt`.
- [x] T8 `.github/workflows/pages.yml` (LP7). `actionlint` isn't installed. Ruby's YAML parser
  reads it, and it was read against AGENTS.md's budget rules:
  - Ubuntu runner, 5-minute timeouts;
  - artifact `retention-days: 1`;
  - PR runs cancel in progress, deploys don't.
- [x] T9 Local checks:
  - `node --test tool/site_test.mjs`: 11 pass.
  - In `apps/bodega`:
    - `flutter analyze`: no issues;
    - `flutter test`: 1421 pass, 8 skipped (the generator);
    - `tool/check_layers.sh`: OK.
  - `tool/version.sh check`: OK at 1.21.1.
  - Engine: `dart analyze` is clean, and `switch_links_test` with `docs_versions_test` (which read
    the README) give 39 passes.
  - `pubspec.lock` restored after `pub get`.
  - In headless Chrome, since the browser extension wasn't connected:
    - the download links get v1.21.0's real files and sizes from the GitHub API;
    - on the Mac the hero button is "Download for Mac", linking to the DMG;
    - with Spanish preferred, `<html lang="es">` and the Spanish text, with the screenshots in
      Spanish;
    - at 360 and 1440 px, `scrollWidth` equals the width, with no element past it;
    - without JavaScript, the HTML's links go to the Releases page and the hero's to `#download`.
  - The privacy section is now left-aligned like the others.
- [ ] T10 USER: look at the site at `http://127.0.0.1:8765/`, then approve the commit, the push
  and the PR.
- [ ] T11 After the merge, with the user's go: turn Pages on (`gh api … build_type=workflow`),
  watch the `pages` run, and check the live URL (LP7).
