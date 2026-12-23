// The website's checks (.sdd/archive/2026-12-16-landing/specs/site.md): node --test tool/site_test.mjs
import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';

import { pick, systemOf } from '../site/release.mjs';

const asset = (name) => ({
  name,
  size: 1000000,
  browser_download_url: `https://github.com/dany021115/bodega/releases/download/${name}`,
});
const release = (tag, names, extra = {}) => ({
  tag_name: tag,
  draft: false,
  prerelease: false,
  published_at: '2026-12-16T13:28:14Z',
  assets: names.map(asset),
  ...extra,
});
const all = (v) => [
  `Bodega-${v}-macos-arm64.dmg`,
  `Bodega-${v}-linux-amd64.deb`,
  `Bodega-${v}-linux-x86_64.AppImage`,
];

test('LP2: engine releases, drafts and prereleases are skipped', () => {
  const list = [
    release('engine-wine-11.0-20261126T152916Z-release', ['Bodega-9.9.9-macos-arm64.dmg']),
    release('v1.22.0', all('1.22.0'), { draft: true }),
    release('v1.22.0-rc1', all('1.22.0-rc1')),
    release('v1.22.1', all('1.22.1'), { prerelease: true }),
    release('v1.21.0', all('1.21.0')),
  ];
  for (const suffix of ['-macos-arm64.dmg', '-linux-amd64.deb', '-linux-x86_64.AppImage']) {
    assert.equal(pick(list, suffix).version, '1.21.0', suffix);
  }
  assert.deepEqual(pick(list, '-macos-arm64.dmg'), {
    version: '1.21.0',
    url: 'https://github.com/dany021115/bodega/releases/download/Bodega-1.21.0-macos-arm64.dmg',
    size: 1000000,
    date: '2026-12-16T13:28:14Z',
  });
});

test('LP2: a file still uploading comes from the release before', () => {
  const list = [
    release('v1.22.0', ['Bodega-1.22.0-linux-amd64.deb']),
    release('v1.21.0', all('1.21.0')),
  ];
  assert.equal(pick(list, '-linux-amd64.deb').version, '1.22.0');
  assert.equal(pick(list, '-macos-arm64.dmg').version, '1.21.0');
});

test('LP2: no app release gives nothing', () => {
  assert.equal(pick([], '-macos-arm64.dmg'), null);
  assert.equal(pick([release('engine-x', all('1.0.0'))], '-macos-arm64.dmg'), null);
});

test('LP2: the hero button follows the visitor\'s system', () => {
  const ua = {
    mac: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15',
    linux: 'Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0',
    android: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/140.0 Mobile Safari/537.36',
    windows: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0 Safari/537.36',
    iphone: 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148',
  };
  assert.equal(systemOf({ userAgent: ua.mac, maxTouchPoints: 0 }), 'mac');
  assert.equal(systemOf({ userAgent: ua.mac, maxTouchPoints: 5 }), 'other', 'an iPad');
  assert.equal(systemOf({ userAgent: ua.linux, maxTouchPoints: 0 }), 'linux');
  assert.equal(systemOf({ userAgent: ua.android, maxTouchPoints: 5 }), 'other');
  assert.equal(systemOf({ userAgent: ua.windows, maxTouchPoints: 0 }), 'windows');
  assert.equal(systemOf({ userAgent: ua.iphone, maxTouchPoints: 5 }), 'other');
  // Chrome: its userAgentData wins over a frozen user agent.
  assert.equal(systemOf({ userAgentData: { platform: 'macOS' }, userAgent: ua.windows, maxTouchPoints: 0 }), 'mac');
  assert.equal(systemOf({ userAgentData: { platform: 'Linux' }, userAgent: ua.linux, maxTouchPoints: 0 }), 'linux');
  assert.equal(systemOf({ userAgentData: { platform: 'Android' }, userAgent: ua.android, maxTouchPoints: 5 }), 'other');
  assert.equal(systemOf({ userAgentData: { platform: 'Windows' }, userAgent: ua.windows, maxTouchPoints: 0 }), 'windows');
});

// The rest reads the site's files as text: one hand-written page needs no
// HTML parser.

const site = new URL('../site/', import.meta.url).pathname;
const read = (path) => readFileSync(join(site, path), 'utf8');
const html = read('index.html');
const es = JSON.parse(read('es.json'));
const arb = (lang) =>
  JSON.parse(readFileSync(new URL(`../apps/bodega/lib/l10n/app_${lang}.arb`, import.meta.url), 'utf8'));

const keys = [...html.matchAll(/data-i18n(?:-alt|-label)?="([^"]+)"/g)].map((m) => m[1]);

test('LP3: every translated text has its Spanish, and every Spanish is used', () => {
  assert.deepEqual([...new Set(keys)].sort(), Object.keys(es).sort());
  for (const [key, value] of Object.entries(es)) assert.ok(value.trim(), key);
});

// LP5: the only hosts a link or a resource may name.
const allowed = [
  'https://github.com/dany021115/bodega',
  'https://api.github.com/repos/dany021115/bodega/',
  'https://dany021115.github.io/bodega/',
  'https://www.winehq.org',
  'https://github.com/gauthierpiarrette/highball',
  'https://github.com/athei/mach9',
  'https://areweanticheatyet.com',
];

test('LP5: every absolute URL is on the allowed list', () => {
  const texts = {
    'index.html': html,
    'es.json': read('es.json'),
    'main.js': read('main.js'),
    'release.mjs': read('release.mjs'),
  };
  for (const [file, text] of Object.entries(texts)) {
    for (const [url] of text.matchAll(/(?:https?:)?\/\/[^\s"'<>`)\\]+/g)) {
      // A line comment's `//` in the scripts is not a URL.
      if (url.startsWith('//') && !/^\/\/[\w-]+\.[\w.-]+\//.test(url)) continue;
      assert.ok(allowed.some((prefix) => url.startsWith(prefix)), `${file}: ${url}`);
    }
  }
});

test('LP5: the page loads nothing from another host', () => {
  for (const [, url] of read('style.css').matchAll(/url\("?([^")]*)"?\)/g)) {
    statSync(join(site, url));
  }
  for (const [, url] of html.matchAll(/<(?:link|script|img)\b[^>]*\b(?:href|src)="([^"]*)"/g)) {
    assert.ok(!/^(https?:)?\/\//.test(url), url);
  }
});

test('LP5: the Switch text has no link', () => {
  const block = html.match(/<article[^>]*id="switch">[\s\S]*?<\/article>/)?.[0];
  assert.ok(block, 'the #switch element');
  const spanish = Object.entries(es).filter(([key]) => key.startsWith('switch'));
  assert.ok(spanish.length >= 2);
  for (const text of [block, ...spanish.map(([, value]) => value)]) {
    assert.doesNotMatch(text, /:\/\/|www\.|href/i);
  }
});

test('LP4, LP6: screenshots in both languages, and every image has its alt', () => {
  const images = [...html.matchAll(/<img\b[^>]*>/g)].map((m) => m[0]);
  for (const img of images) {
    const alt = img.match(/\balt="([^"]*)"/);
    assert.ok(alt, `${img} has an alt`);
    // An empty alt marks a decorative image; any other is translated.
    if (alt[1]) assert.match(img, /data-i18n-alt="/, img);
  }
  const shots = images.map((img) => img.match(/data-shot="([^"]+)"/)?.[1]).filter(Boolean);
  assert.equal(shots.length, 3);
  for (const shot of shots) {
    assert.ok(html.includes(`src="img/${shot}-en.png"`), shot);
    for (const lang of ['en', 'es']) statSync(join(site, `img/${shot}-${lang}.png`));
  }
});

test('LP7: the site is at most 8 MB', () => {
  const size = (dir) =>
    readdirSync(dir, { withFileTypes: true }).reduce(
      (sum, entry) =>
        sum + (entry.isDirectory() ? size(join(dir, entry.name)) : statSync(join(dir, entry.name)).size),
      0,
    );
  assert.ok(size(site) <= 8 * 1024 * 1024, `${size(site)} bytes`);
});

const text = (htmlText) => htmlText.replace(/<[^>]+>/g, '').replace(/&nbsp;/g, ' ');

test('LP1: the hero names no backend, engine or prefix', () => {
  const hero = html.match(/<section class="hero">[\s\S]*?<\/section>/);
  for (const line of [hero[0], es.heroTitle, es.heroLede]) {
    assert.doesNotMatch(text(line), /wined3d|DXMT|DXVK|D3DMetal|Mach9|prefix|Rosetta/i);
  }
});

test('LP1: the launchers shown first are ones Bodega can install', () => {
  const strip = html.match(/<section class="launchers">[\s\S]*?<\/section>/)[0];
  assert.doesNotMatch(strip, /Epic|GOG/);
});

test("LP1: no game count, and the app's own words for its buttons", () => {
  const spanish = Object.values(es).join('\n');
  for (const page of [text(html), text(spanish)]) {
    assert.doesNotMatch(page, /\b\d[\d,.]*\s+(games|juegos)\b/i);
  }
  const en = arb('en');
  const esArb = arb('es');
  for (const key of ['navNewBottle', 'bottleDetailAddApp', 'addAppTabOthers', 'navLibrary', 'navBackends', 'navLan', 'bottleLanPlay', 'bottleRetina', 'retinaAuto']) {
    assert.ok(html.includes(en[key]), `English ${key}: ${en[key]}`);
    assert.ok(spanish.includes(esArb[key]), `Spanish ${key}: ${esArb[key]}`);
  }
  assert.ok(html.includes('Open Anyway'));
  assert.ok(spanish.includes('Abrir igualmente'));
});
