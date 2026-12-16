# landing: verify (2026-12-16)

Each requirement of `specs/site.md`, checked on the branch `feat/landing` with the commands'
real output. The live deploy (LP7's first scenario) can only be checked after the merge, in T11.

## Summary

| Req | Status | Evidence |
|---|---|---|
| LP1 Content | Met | Section order, every feature, facts matching the README, LP1 tests |
| LP2 Download buttons | Met | 4 unit tests (one added in verify), the real API in Chrome |
| LP3 Languages | Met | Parity test, and four Chrome runs: Spanish first, saved choice, ES click, back to EN |
| LP4 Screenshots | Met | 8 PNGs, generator skipped without the variable, no font file |
| LP5 Links and privacy | Met | Allowlist, local resources and Switch tests, grep of the change |
| LP6 Look and accessibility | Met after fixes | Contrast computed for every pair; three colors fixed in verify |
| LP7 Deploy | Met locally; live check pending | The workflow's settings; deploy after the merge (T11) |
| LP8 Repo rules | Met | The rule diffs, and `version.sh check` |

## LP1: Content

Section order in `index.html`:

```
<header class="top" <section class="hero" <section id="how" <section id="features" <section id="privacy" <section id="download" <footer
```

The `h3` titles, and the facts compared with the README:

```
== h3 titles: ['Make a bottle', 'Add a launcher', 'Play', 'A native engine for Apple silicon', 'Graphics picked for each game', 'Tested settings', 'Nintendo Switch games on the Mac', 'Gamepads', 'Signed updates', 'A command-line tool', 'Mac', 'Linux']
OK  Mach9 needs 26.4
OK  Mac min 14
OK  Ubuntu
OK  Vulkan/audio
OK  Open Anyway path
OK  no bundling Mach9
OK  D3DMetal import
OK  privacy GitHub asks
OK  status
OK  GPL
OK OK sudo apt install ./Bodega-<version>-linux-amd64.deb
OK OK sudo pacman -U Bodega-<version>-arch-x86_64.pkg.tar.zst
OK OK chmod +x Bodega-<version>-linux-x86_64.AppImage
== non-affiliation matches README: True
== links to docs: True True
```

The `node --test` output, run after the fixes below:

```
ok 11 - LP1: the hero names no backend, engine or prefix
ok 12 - LP1: no game count, and the app's own words for its buttons
```

The second test checks the app's words for its buttons in both languages, against `app_en.arb` and
`app_es.arb`, plus "Open Anyway" and "Abrir igualmente". In apply, "Rosetta" put in the hero and
"893 games" put in a link each made its test fail.

## LP2: Download buttons

```
ok 1 - LP2: engine releases, drafts and prereleases are skipped
ok 2 - LP2: a file still uploading comes from the release before
ok 3 - LP2: no app release gives nothing
ok 4 - LP2: the hero button follows the visitor's system
```

**Found in verify:** Chrome's `--user-agent` doesn't change `navigator.userAgentData`, so the
hero's choice per system couldn't be tested in the browser. The detection moved from `main.js` to
`systemOf()` in `release.mjs`, which test 4 runs on these systems:

- Safari on a Mac, and Safari on an iPad, which says "Macintosh" but has a touch screen;
- Firefox on Linux;
- Chrome on Android, Windows and macOS, through `userAgentData`;
- an iPhone.

Returning `'mac'` without the touch check makes test 4 fail.

In headless Chrome, against the real API, the hero and every file link got the latest app release:

```
"hero": "https://github.com/dany021115/bodega/releases/download/v1.21.0/Bodega-1.21.0-macos-arm64.dmg",
"heroText": ["Download for Mac"],
"files": [
  "-macos-arm64.dmg -> v1.21.0/Bodega-1.21.0-macos-arm64.dmg [1.21.0, 475 MB]",
  "-linux-x86_64.AppImage -> v1.21.0/Bodega-1.21.0-linux-x86_64.AppImage [1.21.0, 223 MB]",
  "-linux-amd64.deb -> v1.21.0/Bodega-1.21.0-linux-amd64.deb [1.21.0, 139 MB]",
  "-arch-x86_64.pkg.tar.zst -> v1.21.0/Bodega-1.21.0-arch-x86_64.pkg.tar.zst [1.21.0, 198 MB]",
  "-linux-x86_64.tar.gz -> v1.21.0/Bodega-1.21.0-linux-x86_64.tar.gz [1.21.0, 250 MB]"
]
```

Without JavaScript, the HTML's own links are these:

```
data-file="-macos-arm64.dmg" href="https://github.com/dany021115/bodega/releases"
data-file="-linux-x86_64.AppImage" href="https://github.com/dany021115/bodega/releases"
data-file="-linux-amd64.deb" href="https://github.com/dany021115/bodega/releases"
data-file="-arch-x86_64.pkg.tar.zst" href="https://github.com/dany021115/bodega/releases"
data-file="-linux-x86_64.tar.gz" href="https://github.com/dany021115/bodega/releases"
id="hero-download" href="#download"
```

## LP3: Languages

```
ok 5 - LP3: every translated text has its Spanish, and every Spanish is used
```

Four runs in headless Chrome, each in a same-origin harness page:

```
{'mode': 'es-first', 'lang': 'es', 'h1': 'Juega tus juegos de Windows en un\xa0Mac.', 'saved': None, 'shot': 'img/library-es.png', 'title': 'Bodega: juega tus juegos de Windows en tu Mac', 'pressed': 'true', ... 'heroText': ['Descargar para Mac']}
{'mode': 'saved-en', 'lang': 'en', 'h1': 'Play your Windows games on a\xa0Mac.', 'saved': 'en', 'shot': 'img/library-en.png', ...}
{'mode': 'click', 'lang': 'es', 'h1': 'Juega tus juegos de Windows en un\xa0Mac.', 'saved': 'es', 'shot': 'img/library-es.png', 'pressed': 'true', ...}
{'mode': 'back', 'lang': 'en', 'h1': 'Play your Windows games on a\xa0Mac.', 'saved': 'en', 'shot': 'img/library-en.png', 'alt': 'Settings: the Native engine (Mach9), installed.'}
```

What each run shows:

- **es-first:** a browser set to Spanish, with nothing saved, opens in Spanish.
- **saved-en:** a saved "en" wins over a Spanish browser.
- **click:** clicking ES switches the text, the title and the screenshots, and saves the choice.
- **back:** going back to EN restores the English, `alt` text included.

## LP4: Screenshots

```
ok 9 - LP4, LP6: screenshots in both languages, and every image has its alt
== LP4 generator skipped
00:00 +0 ~8: All tests skipped.
== no fonts in change
none
```

- In apply, `flutter test` gave 1421 passes with the generator's 8 tests skipped. The images
  kept their timestamps.
- `BODEGA_SITE_SHOTS=1` wrote the 8 PNGs, and the bundled screenshots were checked by eye.
- The sample data:
  - the bottles are called "Steam" and "Games";
  - the games are catalog entries rated Works in `docs/games.md`;
  - the launchers are the catalog's own entries, with their real statuses and hosts;
  - nothing is read from the user's Bodega folder, and there is no Switch view.

## LP5: Links and privacy

```
ok 6 - LP5: every absolute URL is on the allowed list
ok 7 - LP5: the page loads nothing from another host
ok 8 - LP5: the Switch text has no link
```

- In apply, a Google Fonts `<link>` failed both URL tests, and a link in the Switch text failed
  the Switch test.
- A grep of every new file for emulator names and hosts, `prod.keys` and `nintendo.com` found
  only `pueden`, a Spanish word that contains `eden`. A whole-word search finds nothing:

  ```
  no whole-word 'eden' (the earlier hit was 'pueden')
  ```

## LP6: Look and accessibility

Landmarks, `h1` and focus:

```
1                                   (h1)
   1 <footer    1 <header    1 <main
54:a:focus-visible, button:focus-visible {
```

- No `animation`, `transition` or `@keyframes` in the CSS: the count is 0.
- Lazy images: `popular`, `native` and `bottle`. `library`, the hero, loads at once.
- Overflow, measured in same-origin iframes (360 px shows 345 because of the iframe's scrollbar):

  ```
  a client=345 scroll=345 wide=[]
  b client=1425 scroll=1425 wide=[]
  ```

**Contrast**, computed for every text and background pair the page uses. Three pairs fell under
4.5:1 and were fixed in verify:

| Theme | Pair | Before | After |
|---|---|---|---|
| Dark | Link on the grey bands | `#0A84FF`, 4.25 | `#409CFF` (the app's `statusReported`), 5.47 |
| Light | "Works" chip on white | `#248A3D`, 4.40 | `#1F7A35`, 5.39 |
| Both | The version and size in the button, white at 90 % on `#0071E3` | about 4.1 | white, 4.70 |

The other pairs:

```
light text/bg 16.83 | text/band 15.08 | muted/bg 5.99 | muted/band 5.37 | link/bg 5.57 | link/band 4.99 | blocked/bg 5.38 | blocked/band 4.83 | text/surface(code) 15.46
dark  text/bg 16.67 | text/band 15.49 | muted/bg 7.54 | muted/band 7.01 | works/bg 8.25 | blocked/bg 4.89 | blocked/band 4.55 | text/surface(code) 13.94
white/button #0071e3 4.7
```

## LP7: Deploy

```
26:  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
30:    runs-on: ubuntu-24.04
31:    timeout-minutes: 5
36:        run: node --test tool/site_test.mjs
40:    if: github.event_name != 'pull_request'
41:    runs-on: ubuntu-24.04
42:    timeout-minutes: 5
44:      pages: write
45:      id-token: write
47:      name: github-pages
51:      - uses: actions/upload-pages-artifact@v3
54:          retention-days: 1
56:        uses: actions/deploy-pages@v4
```

```
ok 10 - LP7: the site is at most 8 MB          (site/ is 3.8 MB)
```

**Pending, T11:** turning Pages on, the first deploy, and the live URL answering 200 with the
latest release. These can only happen after the merge.

## LP8: Repo rules

```
+... and the `[es]` keys of `packaging/linux/bodega.desktop`, and the website's `site/es.json`;
+- `site/`: the website, plain HTML, CSS and JavaScript with no build step, deployed to GitHub Pages by `.github/workflows/pages.yml`. ...
+node --test tool/site_test.mjs   # the website's checks; serve it with: python3 -m http.server -d site
+BODEGA_SITE_SHOTS=1 flutter test test/site_screenshots_test.dart   # in apps/bodega, on a Mac: ...
+... nor do the website's files: `site/`, `tool/site_test.mjs`, `.github/workflows/pages.yml` and `apps/bodega/test/site_screenshots_test.dart`.
+Website: https://dany021115.github.io/bodega/
-version: 1.21.0+30
+version: 1.21.1+31
+      | grep -Ev '^(\.sdd/|\.claude/|AGENTS\.md$|site/|tool/site_test\.mjs$|\.github/workflows/pages\.yml$|apps/bodega/test/site_screenshots_test\.dart$)|\.md$' || true)
```

```
OK: version 1.21.1 (tag v1.21.0).
```

In apply, the same regex let through the site files, the test, the workflow and the generator. It
still counted `apps/bodega/lib/main.dart`, `tool/version.sh`, `.github/workflows/test.yml` and
`apps/bodega/test/site_other.dart` as product changes.

## Changes made in verify

- `systemOf()` moved from `main.js` to `release.mjs`, with its test (LP2). `design.md` §3 was
  updated to match.
- `style.css`: three colors for AA (LP6). The CSS comment lists every change from the app's
  palette.
- `tool/site_test.mjs` now has 12 tests, and all pass.
