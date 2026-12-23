// The language switch (LP3) and the download buttons (LP2). Without this
// script the page is English, and every download goes to the Releases page.
import { pick, releases, systemOf } from './release.mjs';

const english = new Map(); // element -> its English, saved before the first switch
let spanish;

async function setLanguage(lang) {
  if (lang === 'es') spanish ??= await (await fetch('es.json')).json();
  for (const el of document.querySelectorAll('[data-i18n], [data-i18n-alt], [data-i18n-label]')) {
    if (!english.has(el)) {
      english.set(el, {
        html: el.innerHTML,
        alt: el.getAttribute('alt'),
        label: el.getAttribute('aria-label'),
        content: el.getAttribute('content'),
      });
    }
    const en = english.get(el);
    const text = (key, fallback) => (lang === 'es' ? spanish[key] : fallback);
    if (el.dataset.i18n) {
      if (el.tagName === 'META') el.setAttribute('content', text(el.dataset.i18n, en.content));
      else if (el.tagName === 'TITLE') document.title = text(el.dataset.i18n, en.html);
      else el.innerHTML = text(el.dataset.i18n, en.html);
    }
    if (el.dataset.i18nAlt) el.setAttribute('alt', text(el.dataset.i18nAlt, en.alt));
    if (el.dataset.i18nLabel) el.setAttribute('aria-label', text(el.dataset.i18nLabel, en.label));
  }
  for (const img of document.querySelectorAll('img[data-shot]')) {
    img.src = `img/${img.dataset.shot}-${lang}.png`;
  }
  for (const button of document.querySelectorAll('[data-lang]')) {
    button.setAttribute('aria-pressed', String(button.dataset.lang === lang));
  }
  document.documentElement.lang = lang;
}

function firstLanguage() {
  const saved = localStorage.getItem('lang');
  if (saved === 'en' || saved === 'es') return saved;
  return (navigator.languages?.[0] ?? navigator.language ?? '').startsWith('es') ? 'es' : 'en';
}

for (const button of document.querySelectorAll('[data-lang]')) {
  button.addEventListener('click', () => {
    localStorage.setItem('lang', button.dataset.lang);
    setLanguage(button.dataset.lang);
  });
}
const lang = firstLanguage();
if (lang !== 'en') setLanguage(lang);

// Downloads: every link names its file by the end of its name.
const list = await releases();
const megabytes = (file) => `${Math.round(file.size / 1e6)} MB`;
for (const link of document.querySelectorAll('a[data-file]')) {
  const file = pick(list, link.dataset.file);
  if (!file) continue;
  link.href = file.url;
  const meta = link.querySelector('[data-meta]');
  if (meta) meta.textContent = megabytes(file);
}
for (const name of document.querySelectorAll('[data-name]')) {
  const file = pick(list, name.dataset.name);
  if (file) name.textContent = file.url.split('/').pop();
}
// A file no release has yet: a note in place of its button.
for (const soon of document.querySelectorAll('[data-soon]')) {
  if (list.length === 0 || pick(list, soon.dataset.soon)) continue;
  soon.hidden = false;
  document.querySelector(`a[data-file="${soon.dataset.soon}"]`).hidden = true;
}

function showMeta() {
  for (const meta of document.querySelectorAll('[data-for]')) {
    const file = pick(list, meta.dataset.for);
    if (!file) continue;
    const date = new Date(file.date).toLocaleDateString(document.documentElement.lang, {
      day: 'numeric',
      month: 'short',
      year: 'numeric',
    });
    const fields = { version: file.version, size: megabytes(file), date };
    for (const el of meta.querySelectorAll('[data-field]')) el.textContent = fields[el.dataset.field];
    meta.hidden = false;
  }
}
showMeta();
new MutationObserver(showMeta).observe(document.documentElement, { attributeFilter: ['lang'] });

// The hero: the visitor's system first, the other one beside it.
const os = systemOf(navigator);
const hero = document.getElementById('hero-download');
const other = document.getElementById('hero-other');
if (os === 'linux' || os === 'windows') {
  other.href = '#mac';
  other.querySelector('span').textContent = 'Mac';
}
const heroFile = { mac: '-macos-arm64.dmg', linux: '-linux-x86_64.AppImage' }[os];
const heroPick = heroFile && pick(list, heroFile);
// Windows goes to its own download, which says it has only the rooms.
if (os === 'windows') hero.href = '#windows';
if (heroPick || os === 'windows') {
  for (const span of hero.querySelectorAll('[data-os]')) span.hidden = span.dataset.os !== os;
}
if (heroPick) {
  hero.href = heroPick.url;
  document.getElementById('hero-meta').textContent = `${heroPick.version}, ${megabytes(heroPick)}`;
}
