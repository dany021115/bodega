# landing: design

## 1. Files

```
site/
  index.html     English page; every translatable element carries data-i18n*
  style.css      palette from color.dart, light and dark by prefers-color-scheme
  main.js        <script type="module">: language, then download buttons
  release.mjs    pick(releases, suffix) and the API call; imported by main.js and the test
  es.json        { "key": "Spanish HTML" }
  img/           icon.png (256 px), favicon.png (64 px), <view>-<en|es>.png
tool/site_test.mjs
.github/workflows/pages.yml
apps/bodega/test/site_screenshots_test.dart
```

There is no build step: the folder is what Pages serves. All internal paths are relative, so the
same files work from `http://localhost:8000/` and from `/bodega/`.

## 2. Language

- `index.html` holds the English. Each translated element carries a key:
  - `data-i18n="key"` for its inner HTML;
  - `data-i18n-alt` for its `alt`;
  - `data-i18n-label` for its `aria-label`.
- `main.js` swaps languages:
  - The first time it switches to Spanish, it saves the English of each element in a `Map`.
  - To go to Spanish, it fetches `es.json` and sets each element from it.
  - To go back to English, it restores the saved English.
- A value may hold inline tags, such as `<code>`, `<strong>` and `<a>`. Setting them as inner HTML
  is safe here because `es.json` is our own static file, and the test checks its links like the
  page's.
- Screenshots: each `img` with a `data-shot="library"` gets `img/library-<lang>.png`.
- The page title and meta description are keys `title` and `description`.
- The order of choice is: what was saved in `localStorage` under `lang`, then the browser's first
  language starting with `es`, then English.

## 3. Release pick

```js
// release.mjs
export const RELEASES = 'https://api.github.com/repos/dany021115/bodega/releases?per_page=30';
const APP_TAG = /^v\d+\.\d+\.\d+$/;
export function pick(releases, suffix) {
  for (const r of releases) {
    if (r.draft || r.prerelease || !APP_TAG.test(r.tag_name)) continue;
    const a = r.assets.find((a) => a.name.endsWith(suffix));
    if (a) return { version: r.tag_name.slice(1), url: a.browser_download_url, size: a.size };
  }
  return null;
}
```

- The API lists releases newest first, and the app's update check reads the same list.
- `main.js` makes one `fetch`.
- Every `a[data-file="<suffix>"]` whose `pick` finds a file gets its URL, and its
  `[data-meta]` child gets the version and size.
- An error leaves the HTML as it was: the links to the Releases page.
- How the visitor's system is detected: `systemOf(navigator)` in `release.mjs`, so the test can
  run it, reads `navigator.userAgentData?.platform`, falling back to `navigator.userAgent`.
  - `/Mac/` means Mac.
  - `/Linux/` without `Android` means Linux.
  - Safari on Apple silicon reports "Intel", so the button says "for Mac with Apple silicon" and
    the requirements sit right under it.

## 4. Screenshots

- The generator is a `testWidgets` per view, with
  `skip: !(Platform.isMacOS && Platform.environment['BODEGA_SITE_SHOTS'] == '1')`.
- Fonts are loaded once, in `setUpAll`, with `FontLoader`:
  - `/System/Library/Fonts/SFNS.ttf` as `.AppleSystemUIFont`, which Material uses on macOS;
  - `MaterialIcons-Regular.otf` from the Flutter SDK's cache;
  - any icon font the app's pubspec declares.
- `debugDefaultTargetPlatformOverride = TargetPlatform.macOS`, so the widgets take their macOS
  look.
- The window is set to `tester.view.physicalSize = 2560×1600` with `devicePixelRatio = 2`. The
  image is taken from the `RepaintBoundary` around the app with
  `toImage(pixelRatio: 2)` → PNG → `site/img/<view>-<lang>.png`.
- The data comes from the fakes and sample entities the pages tests already use
  (`test/support/pump.dart`, `pages_test.dart`). Fakes that are private to `pages_test.dart` are
  copied, the few that are needed, rather than refactoring that file.
- Images are written with `runAsync`, since file I/O and `toImage` need real async in a widget
  test.

## 5. Checks (`tool/site_test.mjs`)

- It uses Node's `node:test` and `node:assert`, with no packages.
- It reads the files as text:
  - links: regexes for `href|src|content="…"` and quoted `https://` strings;
  - keys: regexes for the `data-i18n*` attributes.
- Text-level checks are enough for one hand-written page. It needs no HTML parser.
- `pick` is imported from `../site/release.mjs` and run on inline fixtures for the LP2 scenarios.

## 6. Pages workflow

- It uses `actions/checkout@v4`, `actions/upload-pages-artifact@v3` (`path: site`,
  `retention-days: 1`) and `actions/deploy-pages@v4`.
- Node comes preinstalled on `ubuntu-24.04`, so no setup step is needed.
- Turning Pages on once:
  `gh api -X POST repos/dany021115/bodega/pages -f build_type=workflow`. It needs the user's go.
