# Site feedback: exploration

Date: 2026-12-23. Phase 1 of 5. No code changed.

## Problem

The user wants to know what people think of Bodega: a like or a dislike, and comments, on the
website. Decided by the user on 2026-12-23:

- No account is needed to give an opinion.
- Comments are public at once, with no approval first.
- Stored in Supabase, in a new project of the user's (the proposal they accepted).

## What it touches

| Where | Today | Why it matters |
|---|---|---|
| `site/index.html` | One hand-written page; sections `how`, `features`, `privacy`, `download` | A new section goes in it, in the same design |
| `site/main.js` | `setLanguage` swaps each `data-i18n*` text; remembers `lang` in `localStorage` | Placeholders have no `data-i18n-*` yet; dates and counts drawn by script must follow the language |
| `site/es.json` | One entry per key; the test fails on a missing or unused one | The form's messages (sent, too fast, no links...) need keys as well |
| `site/release.mjs` | The page's only request, to GitHub's API; an error gives an empty list | The same pattern fits: if the server fails, the page still works |
| `tool/site_test.mjs:100` | The list of allowed URL prefixes | The Supabase project's URL must be added |
| `tool/site_test.mjs`, LP5 | No `<link>`, script, font or image from another host | Kept: plain `fetch`, no `supabase-js` from a CDN |
| `privacySite`, `privacyText` | "no analytics and no cookies. Your browser asks GitHub once" | False once the page also asks Supabase: must say what is stored |
| Archived landing spec, LP1 and LP5 | Say what the page loads | Amended with a dated note, as before |
| `docs/what-bodega-touches.md` | The hosts the **app** contacts | Unchanged: the app sends nothing new |

Site-only changes don't raise the version. A `.sql` file outside `site/` is not on the docs-only
list of `AGENTS.md` and `tool/version.sh`; inside `site/` it would be published. To settle.

## Constraints

- **Plain files, no build step**, no script from another host.
- **The key in the page is public.** Anyone can call the server without the page, so every rule
  (length, links, limits, one vote) must hold in the database, not in JavaScript.
- **No direct access to the tables**: visitors get only functions to vote, to comment and to read
  what is visible. No function returns an id, a hash or a hidden comment.
- **Comments are untrusted text**: drawn with `textContent`, never `innerHTML`, unlike the page's
  own translated texts.
- **The secret keys** (`secret`, `service_role`) never reach the repo, the page or an agent.
- **Shared addresses**: many homes and phones share one public IP. One vote per IP would silence
  real people. A random id kept by the browser tells voters apart, and the IP only limits how fast
  one place can write.
- **The repo's rules on content** cover what visitors write as well: links to emulators or ways to
  get keys could appear in a comment. Refusing links helps; the user removes the rest by hand.
- **Accessibility and look**: real buttons with their state, labels, visible focus, 360 px.

## Known limits, accepted with "public at once"

- An insult or spam can be seen until the user hides it.
- With no accounts, clearing the browser's data allows voting again.

## Checked in Supabase's documentation (2026-12-23, through web search summaries)

- The free plan pauses a project after a week with too little activity, and it can be resumed from
  the panel. It allows 500 MB of database per project and two active projects.
  ([pricing](https://supabase.com/pricing))
- Its guide limits requests by the caller's IP, from `x-forwarded-for` in `request.headers`
  ([guide](https://supabase.com/docs/guides/api/securing-your-api)). A caller may be able to forge
  that header, so which header is safe is checked on the real project in apply.
- The publishable key goes in the `apikey` header and acts as the `anon` role. New functions can be
  run by `anon` unless `execute` is taken from `public`, `anon` and `authenticated`.
  ([keys](https://supabase.com/docs/guides/getting-started/api-keys))

## Settled with the user (2026-12-23)

1. New comments are seen in Supabase's panel; no email for now.
2. The page shows both totals, likes and dislikes.
