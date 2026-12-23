# landing: spec

Every fact the site states must match the README and the code at the time of writing. The source
of each fact is in `exploration.md`.

*Amended on 2026-12-23: the user's own design, made in Pencil.* The page takes its layout, colors
and type; the design's texts and pictures were samples, so the page keeps true ones. Where this
list and a rule below differ, this list wins:

- **Content (LP1).** New: Play with friends (`id="friends"`), what leaves the computer as a table,
  and Windows' rooms in Download. The launchers named are only those Bodega can install, so not
  Epic Games Launcher or GOG Galaxy.
- **Downloads (LP2).** `pick` also gives the release's date. Windows' installer ends in
  `-windows-setup.exe`; while no release has it, a note takes the place of its button. Under
  the hero's button for the visitor's system are the other systems', each going to its download
  below. On Windows the first one goes there too, as that part says it has only the rooms.
- **Screenshots (LP4).** Three views, in both languages: `library`, `popular` cropped to its
  dialog, and `lan`, a room with three players cropped to the page. `bottle` and `native` are gone.
- **Look (LP6).** Dark only, with Privacy on paper. Colors come from the design, not from
  `color.dart`. The fonts are served from `site/fonts/`, never from another host.

## LP1: Content

**One page**, `site/index.html`, with these sections in this order:

- header;
- hero;
- how it works (`id="how"`);
- features (`id="features"`);
- privacy (`id="privacy"`);
- download (`id="download"`);
- footer.

- **Hero.**
  - One line on what Bodega is: Windows games on a Mac with Apple silicon or a Linux PC, free and
    open source. The line names no backend, no engine and no "prefix".
  - A download button, chosen per LP2.
  - A link to the GitHub repo.
  - The main screenshot.
- **How it works.** Three steps, named as the app names them:
  1. **New bottle**, with one plain line on what a bottle is.
  2. **Add app** → **Popular**, then a launcher, such as Steam or the EA app, installed from the
     vendor's own server.
  3. Play from the Library.
- **Features.** Each item has a short title and one or two lines:
  - **Native engine (Mach9).** It runs games without Rosetta and can use much less CPU. It needs
    macOS 26.4 or later. Bodega downloads it from Mach9's own release and never bundles it.
  - **Graphics picked per game.** Bodega reads the game's `.exe` and picks a backend, and the user
    can choose another.
  - **Tested settings.** Known games come with settings, and each shows its rating and its
    anti-cheat status before installing. This item links to `docs/games.md` on GitHub, and gives
    no game count.
  - **Nintendo Switch games on the Mac,** through an emulator the user installs, with their own
    keys, firmware and games, from their own console. See LP5 for the rules this text follows.
  - **Gamepads.**
  - **Signed updates.** Bodega asks before installing an update, and checks that the release was
    signed by Bodega's release workflow.
  - **Command line.** The `bodega` tool, built on the same engine as the app.
- **Privacy.**
  - No telemetry.
  - What Bodega asks GitHub on its own: its latest release, Mach9's latest at most once a day,
    and the anti-cheat list once.
  - Everything else is a download the user asks for, from the source's own server.
  - It links to `docs/what-bodega-touches.md` on GitHub.
- **Download.**
  - **Mac.** The DMG. Requirements: Apple silicon, macOS 14 or later, Rosetta 2, and 26.4 or later
    for the Native engine. The first open: macOS blocks the app because it is not notarized, and
    System Settings → Privacy & Security → **Open Anyway** lets it through.
  - **Linux.** The `.deb`, AppImage, `.tar.gz` and Arch package, each with its install command
    from `README.md:136-141`. Requirements: x86_64, Ubuntu 24.04 or later, Vulkan, and PulseAudio
    or PipeWire.
  - **Checksums.** One line on the `SHA256SUMS` files and their signatures, linking to the
    Releases page.
  - **D3DMetal.** It is never offered: one line says the user imports it from Apple's Game Porting
    Toolkit, with no link.
- **Footer.**
  - The status: Bodega is young and moves fast, so expect rough edges.
  - GPL-3.0-or-later.
  - Credits: Wine, with CodeWeavers' LGPL source; Highball and highball-db; Mach9; DXVK, DXMT,
    MoltenVK, vkd3d-proton, Wine Mono, SDL and AreWeAntiCheatYet.
  - The non-affiliation line from `README.md:233-235`, plus: other names and logos belong to their
    owners.

Scenarios:

- *Scenario:* the hero's first line, in both languages, matches none of
  `wined3d|DXMT|DXVK|D3DMetal|Mach9|prefix|Rosetta`, case-insensitive.
- *Scenario:* the page contains "Open Anyway", "New bottle", "Add app" and "Popular", and the
  Spanish has the app's own words for them, from `app_es.arb`.
- *Scenario:* no number of games appears in the page.

## LP2: Download buttons

- **The release.** `release.mjs` reads `https://api.github.com/repos/dany021115/bodega/releases?per_page=30`.
  - It skips drafts, prereleases and every tag that isn't `vX.Y.Z`.
  - For each file it takes the newest such release that has that file, by its name's ending:

    | File | Name ends in |
    |---|---|
    | Mac DMG | `-macos-arm64.dmg` |
    | Debian package | `-linux-amd64.deb` |
    | AppImage | `-linux-x86_64.AppImage` |
    | Tarball | `-linux-x86_64.tar.gz` |
    | Arch package | `-arch-x86_64.pkg.tar.zst` |

  - A release whose Mac files are still uploading therefore doesn't leave the Mac button empty.
- **What each button shows:** the file's direct URL, its version and its size in MB.
- **The hero button.**
  - On a Mac: "Download for Mac", linking to the DMG.
  - On Linux: "Download for Linux", linking to the AppImage.
  - On anything else, such as Windows or a phone: "Download", linking to `#download`, plus a line
    saying which computers Bodega runs on.
- **Without JavaScript, or when the API call fails or gives nothing:** every download link goes to
  `https://github.com/dany021115/bodega/releases`, and no version or size is shown. These links
  are already in the HTML, so the page works before the script runs.

Scenarios:

- *Scenario:* given a release list whose first entry is `engine-wine-…`, followed by `v1.22.0` as
  a draft, then `v1.21.0`: every file comes from `v1.21.0`.
- *Scenario:* `v1.22.0` has the Linux files but no DMG yet, and `v1.21.0` has all of them: the
  Linux files come from `v1.22.0` and the DMG from `v1.21.0`.
- *Scenario:* an empty list, or one with no app release: `pick` returns nothing, and the links
  keep the Releases page.

## LP3: Languages

- **English** is the page's own text in `index.html`.
- **Spanish** is `site/es.json`: one entry for each element marked `data-i18n` (its content),
  `data-i18n-alt` (its `alt`) or `data-i18n-label` (its `aria-label`). It also holds the page
  title and meta description.
- **The language at first visit:** Spanish when the browser's first preferred language starts with
  `es`, otherwise English.
- **EN | ES in the header** switches at once without reloading, and the choice is remembered in
  `localStorage`. `<html lang>` follows the language.
- **Screenshots follow the language:** each has an English and a Spanish file.
- **The Spanish uses the app's own words** for its buttons and pages, from `app_es.arb`, such as
  "Parar", not "Detener".

Scenarios:

- *Scenario:* every `data-i18n*` key in `index.html` is in `es.json`, every `es.json` key is used,
  and no value is empty.
- *Scenario:* with the browser set to Spanish and nothing saved, the page opens in Spanish. After
  clicking EN and reloading, it opens in English.

## LP4: Screenshots

- **What makes them:** `apps/bodega/test/site_screenshots_test.dart`. It renders the app's real
  widgets with sample data and writes PNGs to `site/img/`.
- **When it runs:** only with `BODEGA_SITE_SHOTS=1`, and only on macOS. Otherwise it is skipped,
  so `flutter test` and CI are unchanged.
- **The views**, each in English and Spanish, giving 8 PNGs. All are dark, at 1280×800 logical
  pixels and a pixel ratio of 2:
  1. `library`: the main window, with the sidebar's bottles and a bottle's games. This is the
     hero.
  2. `popular`: Add app → Popular, with the launchers.
  3. `bottle`: a bottle's page, with each game's DirectX label and the bottle's graphics
     setting. *Amended in apply (2026-12-16):* the DirectX label shows on the bottle's page and
     the library, not in a game's options, and the name follows the view.
  4. `native`: Settings, with the Native engine (Mach9) installed.
- **Sample data only.**
  - Bottle names and paths are made up.
  - The games are real catalog entries whose rating in `docs/games.md` is Works, or that are
    Tested on Bodega.
  - Nothing is read from the user's Bodega folder or home.
  - No Switch view.
- **Fonts.** The macOS system font is loaded from `/System/Library/Fonts/SFNS.ttf`, together with
  the icon fonts the app uses, at run time. No font file is added to the repo.

Scenarios:

- *Scenario:* `flutter test` without the variable reports the generator as skipped, and writes
  nothing.
- *Scenario:* `git ls-files` lists no `.ttf` or `.otf` file under `site/` or `apps/bodega/test/`.
- *Scenario:* `index.html` names `img/<view>-en.png` for the 4 views, and `es.json` names the
  `-es` ones. All 8 files exist.

## LP5: Links and privacy

- **What the page loads:** only files from `site/`. The one exception is the release list from
  `api.github.com/repos/dany021115/bodega/`. There is no analytics, no font, script, style or
  image from another host, and no embed. *Amended (2026-12-23):* visitors' opinions are a second
  exception, asked of Bodega's Supabase project as `.sdd/archive/2026-12-23-site-feedback/` says.
- **Every absolute URL** in `index.html`, `es.json`, `main.js` and `release.mjs` starts with one of:
  - `https://github.com/dany021115/bodega`
  - `https://api.github.com/repos/dany021115/bodega/`
  - `https://dany021115.github.io/bodega/`, for the social-preview tags
  - `https://www.winehq.org`
  - `https://github.com/gauthierpiarrette/highball`
  - `https://github.com/athei/mach9`
  - `https://areweanticheatyet.com`
- **Switch text**, `index.html`'s `id="switch"` element and every `es.json` key starting with
  `switch`, follows the repo's Switch rules:
  - It has no link: no `://`, no `www.` and no `href`.
  - It says only that the user installs the emulator themselves, and that keys, firmware and games
    are the user's own, from their own console.
  - Nothing says how to obtain or dump them, or how to make an nxnative app.
  - "Nintendo Switch" appears only as descriptive text, with no Nintendo logo or image.

Scenarios:

- *Scenario:* `tool/site_test.mjs` fails when a test copy of `index.html` gains a `<link>` to
  another host, or an `<a>` to a host not on the list.
- *Scenario:* the `#switch` element and the `switch*` values contain no `://`, `www.` or `href`.

## LP6: Look and accessibility

- **Colors** come from `apps/bodega/lib/device/theme/color.dart`, dark or light by
  `prefers-color-scheme`.
- **The font** is the system stack, starting with `-apple-system` and `system-ui`.
- **Layout** reads at 360 px wide and at 1440 px, with no horizontal scroll.
- **Semantics:**
  - landmarks (`header`, `main`, `footer`) and a single `h1`;
  - every `img` has an `alt`, in both languages;
  - keyboard focus is visible;
  - text meets WCAG AA contrast against its background.
- **No animation.**
- **Below the hero,** screenshots use `loading="lazy"`.

Scenarios:

- *Scenario:* every `<img>` in `index.html` has an `alt`, and every non-empty one has a
  `data-i18n-alt` key. *Amended in apply (2026-12-16):* the header's icon sits beside the word
  "Bodega", so it is decorative and its `alt` is empty, as WCAG asks.
- *Scenario:* in Chrome at 360 px and 1440 px, `document.documentElement.scrollWidth` is at most
  the window's width.

## LP7: Deploy

- **The workflow** is `.github/workflows/pages.yml`, named `pages`.
- **It runs on:**
  - pull requests that touch `site/**`, `tool/site_test.mjs` or itself;
  - pushes to `main` that touch the same paths;
  - by hand.
- **Job `check`:** runs on `ubuntu-24.04`, with a 5-minute timeout, and runs
  `node --test tool/site_test.mjs`.
- **Job `deploy`:**
  - It needs `check`, and runs only for a push to `main` or a run by hand.
  - It uploads `site/` with `actions/upload-pages-artifact` and `retention-days: 1`, then deploys
    with `actions/deploy-pages`.
  - Its permissions are `pages: write` and `id-token: write`, and it runs in the `github-pages`
    environment.
- **Concurrency:** one group per ref. Runs in progress are cancelled only for pull requests.
- **Pages** is turned on once, with the source "GitHub Actions", after the user's go.

Scenarios:

- *Scenario:* after the merge, `https://dany021115.github.io/bodega/` answers 200 and shows the
  page, and its download buttons name the latest app release.
- *Scenario:* `site/` is at most 8 MB.

## LP8: Repo rules

- **`.claude/CLAUDE.md`:**
  - "Language" adds `site/es.json` to the Spanish files allowed.
  - "Repo" adds a `site/` line: the website, plain files, deployed by `pages.yml`.
  - "Commands" adds `node --test tool/site_test.mjs` and the screenshot command.
- **Docs-only files.** AGENTS.md's "Versioning" adds these to the docs-only list, which doesn't
  raise the version, and `tool/version.sh check` leaves out the same paths:
  - `site/`
  - `tool/site_test.mjs`
  - `.github/workflows/pages.yml`
  - `apps/bodega/test/site_screenshots_test.dart`
- **README.** Its first lines give the website's address.

Scenarios:

- *Scenario:* with only site files changed since the last tag, and the version unchanged,
  `tool/version.sh check` says OK.
- *Amended in apply (2026-12-16):* this delivery itself changes `tool/version.sh`, which is a
  product file, so it raises PATCH once, to 1.21.1 (the user's choice). Later site-only changes
  don't.
- *Scenario:* the same check still fails when an app file changes and the version stays.
