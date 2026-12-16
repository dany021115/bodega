# landing: proposal

## Why

Bodega has no website. People reach it only through the GitHub repo, whose README is written for
readers who already know Wine, bottles and graphics backends. A landing page should say in plain
words what Bodega is and how it works, show it, and let people download the right file for their
computer. The user's decisions of 2026-12-16 set its shape:

- English first, with a Spanish translation and a language switch;
- hosted on GitHub Pages from `site/` in this repo;
- screenshots rendered from the app's real widgets with sample data.

The exploration (`exploration.md`) settled the open questions with the recommended answers, which
the user approved on 2026-12-16:

- the download buttons look up the latest app release in the visitor's browser;
- Pages is turned on with `gh` after the user's go;
- site-only changes don't raise the version;
- Switch gets one careful line;
- the site is plain HTML, CSS and JavaScript, with no build step;
- launcher logos may show in screenshots, as in the app;
- the site uses the default address.

## What

**The site, `site/`** (one page, no build step, nothing loaded from other hosts):

- `index.html`: the English page.
- `style.css`: the app's palette, light or dark following the system, and the system font.
- `main.js`: the language switch and the download buttons.
- `release.mjs`: picks the latest app release and its files from the GitHub API, filtered as the
  app filters (`^vX.Y.Z$`).
- `es.json`: the Spanish translation.
- `img/`: the app icon, a favicon, and the screenshots in English and Spanish.

The page has these sections:

1. **Header**: the icon, "Bodega", links to the sections and to GitHub, and EN | ES.
2. **Hero**: what Bodega is in one line, a download button chosen for the visitor's system, and
   the main screenshot.
3. **How it works**: three steps. Make a bottle, add a launcher from Popular, play.
4. **Features**:
   - the Native engine (Mach9);
   - a graphics backend picked per game;
   - tested settings and anti-cheat status from the catalog;
   - Nintendo Switch games on the Mac, through an emulator the user installs;
   - gamepads;
   - signed updates;
   - the `bodega` command-line tool.
5. **Privacy**: no telemetry, and what Bodega contacts, linking to `docs/what-bodega-touches.md`.
6. **Download**: macOS and Linux, with each file's version and size, the requirements, the first
   open on the Mac ("Open Anyway"), and the Linux install commands.
7. **Footer**: an honest status (young, rough edges), the license, credits, and the
   non-affiliation line.

**Screenshots**: `apps/bodega/test/site_screenshots_test.dart`.

- It renders four app views with sample data, in English and Spanish, into `site/img/`.
- It runs only on a Mac, when asked: `BODEGA_SITE_SHOTS=1`.
- It loads macOS's own SF font at run time and never copies it into the repo.

**Checks**: `tool/site_test.mjs`, run with `node --test`. It checks:

- the release pick;
- that every translated text has its Spanish, and the other way round;
- that every link and resource is on an allowed list, so no emulator link and no third-party host
  gets in;
- the Switch wording;
- the images;
- the site's size.

**Deploy**: `.github/workflows/pages.yml`. On a pull request that touches the site, it runs the
checks. On a push to `main`, it runs them and then deploys `site/` to Pages.

**Repo rules**:

- `.claude/CLAUDE.md`:
  - "Language" names `site/es.json` as a translation;
  - "Repo" describes `site/`;
  - "Commands" lists the site's commands.
- AGENTS.md and `tool/version.sh check`: site-only files join the docs-only list.
- The README gets the website's address.

## Impact

- **The app**: unchanged. The only new file under `apps/` is a test that is skipped unless asked
  for.
- **The version**: 1.21.1, once, because this change edits `tool/version.sh` (amended in apply,
  the user's choice). Later site-only changes don't raise it.
- **GitHub**: Pages gets turned on with the source "GitHub Actions", and the site is served at
  `https://dany021115.github.io/bodega/`. The deploy job runs on a standard Ubuntu runner, and
  its artifact is kept for one day.
- **Visitors**: the page sends no analytics, and loads nothing from other hosts but one call, from
  their browser to the GitHub API, to find the latest release.
- **Out of scope**:
  - a custom domain;
  - a game-list page (the site links to `docs/games.md`);
  - light-theme screenshots;
  - a `?lang=` link;
  - analytics of any kind.
