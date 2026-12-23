// The website's checks (.sdd/archive/2026-12-16-landing/specs/site.md): node --test tool/site_test.mjs
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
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
const feedbackSql = 'supabase/migrations/20261223180000_feedback.sql';
const allowed = [
  'https://github.com/dany021115/bodega',
  'https://api.github.com/repos/dany021115/bodega/',
  'https://dany021115.github.io/bodega/',
  'https://www.winehq.org',
  'https://github.com/gauthierpiarrette/highball',
  'https://github.com/athei/mach9',
  'https://areweanticheatyet.com',
  'https://rbtavsmkdyvoauxncbph.supabase.co',
];

test('LP5: every absolute URL is on the allowed list', () => {
  const texts = {
    'index.html': html,
    'es.json': read('es.json'),
    'main.js': read('main.js'),
    'release.mjs': read('release.mjs'),
    'feedback.mjs': read('feedback.mjs'),
  };
  for (const [file, text] of Object.entries(texts)) {
    for (const [url] of text.matchAll(/(?:https?:)?\/\/[^\s"'<>`)\\]+/g)) {
      // A line comment's `//` in the scripts is not a URL.
      if (url.startsWith('//') && !/^\/\/[\w-]+\.[\w.-]+\//.test(url)) continue;
      assert.ok(allowed.some((prefix) => url.startsWith(prefix)), `${file}: ${url}`);
    }
  }
});

test('SF7: no secret key, and the opinions\' messages are all there', () => {
  for (const file of readdirSync(site, { recursive: true }).filter((f) => /\.(html|m?js|json|sql|css)$/.test(f))) {
    assert.doesNotMatch(read(file), /sb_secret_|service_role|eyJhbGci/, file);
  }
  for (const [, reason] of read(feedbackSql).matchAll(/raise exception '(\w+)'/g)) {
    // 'vote' is only for a call the page never makes.
    if (reason !== 'vote') assert.ok(html.includes(`data-said="${reason}"`), reason);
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

// The comments' database (.sdd/archive/2026-12-23-site-feedback, SF1 to SF4), in a PostgreSQL
// made for the test, with the roles and the open defaults Supabase has.
const bin = ['pg_config', '/opt/homebrew/bin/pg_config', '/usr/bin/pg_config']
  .map((tool) => spawnSync(tool, ['--bindir'], { encoding: 'utf8' }).stdout?.trim())
  .concat(existsSync('/usr/lib/postgresql') ? readdirSync('/usr/lib/postgresql').map((v) => `/usr/lib/postgresql/${v}/bin`) : [])
  .find((dir) => dir && existsSync(join(dir, 'initdb')));

test('SF1 to SF4: the comments\' database', { skip: !bin && !process.env.CI && 'no PostgreSQL here' }, () => {
  assert.ok(bin, 'GitHub\'s runner has PostgreSQL');
  const dir = mkdtempSync(join(tmpdir(), 'bodega-'));
  const run = (tool, args, input) => {
    const out = spawnSync(join(bin, tool), args, { encoding: 'utf8', input, env: { ...process.env, LC_ALL: 'C' } });
    return { ok: out.status === 0, out: out.stdout?.trim(), error: out.stderr?.trim() };
  };
  const sql = (text) => run('psql', ['-XqAt', '-v', 'ON_ERROR_STOP=1', '-h', dir, '-U', 'postgres'], text);
  const must = (text) => {
    const answer = sql(text);
    assert.ok(answer.ok, answer.error);
    return answer.out;
  };
  // As the page calls it: the public key's role, from an address.
  const asked = (text, address = '1.1.1.1') =>
    sql(`set role anon; set request.headers = '{"cf-connecting-ip":"${address}"}'; ${text};`);
  const call = (text, address) => {
    const answer = asked(`select ${text}`, address);
    assert.ok(answer.ok, answer.error);
    return JSON.parse(answer.out);
  };
  const refused = (why, text, address) => assert.match(asked(`select ${text}`, address).error, new RegExp(why));
  const [ana, leo] = ['00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002'];
  try {
    const made = run('initdb', ['-D', join(dir, 'data'), '-U', 'postgres', '-A', 'trust', '-E', 'UTF8', '--no-sync']);
    assert.ok(made.ok, made.error);
    // Its log goes to a file: with a pipe, spawnSync would wait for the server.
    const started = run('pg_ctl', ['-D', join(dir, 'data'), '-w', '-l', join(dir, 'log'), '-o', `-c listen_addresses='' -k '${dir}'`, 'start']);
    assert.ok(started.ok, started.error);
    must(`create role anon; create role authenticated;
      grant usage on schema public to anon, authenticated;
      alter default privileges grant all on tables to anon, authenticated;
      alter default privileges grant all on functions to anon, authenticated;`);
    must(read(feedbackSql));
    must(read(feedbackSql)); // again, over itself

    // SF1: one vote each, changed or taken back.
    const totals = ({ up, down, mine }) => [up, down, mine];
    assert.deepEqual(totals(call(`vote('${ana}', 1)`)), [1, 0, 1]);
    assert.deepEqual(totals(call(`vote('${ana}', 1)`)), [1, 0, 1]);
    assert.deepEqual(totals(call(`vote('${leo}', 1)`)), [2, 0, 1]);
    assert.deepEqual(totals(call(`vote('${ana}', -1)`)), [1, 1, -1]);
    assert.deepEqual(totals(call(`vote('${ana}', 0)`)), [1, 0, 0]);
    assert.deepEqual(totals(call('feedback()')), [1, 0, 0]);
    refused('vote', `vote('${ana}', 5)`);
    refused('vote', `vote('${ana}', null)`);

    // SF2 and SF3: what is kept, and what is refused.
    const html = '<img src=x onerror=alert(1)>';
    assert.equal(call(`comment('', '${html}')`).body, html);
    assert.equal(call(`comment(E' A\\nna ', E'  \\u202Euno\\n\\n\\n\\ndos 👨‍👩‍👧 ')`).body, 'uno\n\ndos 👨‍👩‍👧');
    assert.deepEqual(call('feedback()').comments.map((c) => c.name), ['A na', '']);
    assert.deepEqual(Object.keys(call('feedback()').comments[0]), ['name', 'body', 'at']);
    refused('length', `comment('', ' ab ')`);
    refused('length', `comment('', null)`);
    refused('length', `comment('', repeat('a', 501))`);
    refused('length', `comment(repeat('a', 31), 'hola')`);
    for (const link of ['http://x', 'www.x', 'mira Ejemplo.COM/a', 'a.co\u200Bm']) refused('links', `comment('', '${link}')`);
    refused('links', `comment('x.com', 'hola')`);
    refused('repeated', `comment('', '${html.toUpperCase()}')`, '2.2.2.2');
    assert.equal(call(`comment('', 'Va bien con steam.exe, muy bueno.Me gusta')`).name, '');

    // The hour's limits: 5 from one address, 60 from everyone, 30 votes.
    call(`comment('', 'cuatro')`);
    call(`comment('', 'cinco')`);
    refused('slow', `comment('', 'seis')`);
    call(`comment('', 'seis')`, '2.2.2.2');
    must(`insert into private.hits (who, kind) select 'x' || n, 'comment' from generate_series(1, 54) n`);
    refused('slow', `comment('', 'siete')`, '3.3.3.3');
    must(`update private.hits set at = now() - interval '2 hours'`);
    call(`comment('', 'siete')`);
    for (let n = 0; n < 30; n++) call(`vote('${leo}', 1)`, '4.4.4.4');
    refused('slow', `vote('${leo}', 1)`, '4.4.4.4');
    // SF5: a day later the address's hash is gone, and it was never the address.
    assert.equal(must(`select count(*) from private.hits where who like '%.%'`), '0');
    must(`update private.hits set at = now() - interval '25 hours'`);
    call(`vote('${leo}', 1)`);
    assert.equal(must('select count(*) from private.hits'), '1');

    // SF4: hidden, it is off the page.
    must(`update public.comments set hidden = true where body = 'siete'`);
    assert.ok(!call('feedback()').comments.some((c) => c.body === 'siete'));

    // SF3: nothing else is open to the public key.
    for (const table of ['public.votes', 'public.comments', 'private.hits', 'private.salt']) {
      for (const text of [`select * from ${table}`, `delete from ${table}`, `insert into ${table} default values`]) {
        assert.match(asked(text).error, /permission denied/, text);
      }
    }
    assert.match(asked('update public.comments set hidden = true').error, /permission denied/);
    refused('permission denied', `private.count_hit('vote', 1, 1)`);
    assert.equal(
      must(`select string_agg(p.proname, ',' order by p.proname) from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname in ('public', 'private') and has_function_privilege('anon', p.oid, 'execute')`),
      'comment,feedback,vote',
    );
  } finally {
    run('pg_ctl', ['-D', join(dir, 'data'), '-m', 'immediate', 'stop']);
    rmSync(dir, { recursive: true, force: true });
  }
});
