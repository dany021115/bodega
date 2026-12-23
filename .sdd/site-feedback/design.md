# Site feedback: design

- **`site/supabase/migrations/20261223180000_feedback.sql`** (safe to run twice). A Supabase migration, so later changes are new files
  beside it. It sits in `site/` so that it follows the website's
  versioning rule; being published does no harm, as the repo is public.
  - Schema `private`, which the Data API doesn't serve: `salt` (one random value) and
    `hits(who, kind, at)`.
  - In `public`, with row level security on and no policy: `votes(voter uuid primary key, value)`
    and `comments(id, name, body, hidden, at)`, so the user sees them in the table editor.
  - `feedback(voter)` gives `{up, down, mine, comments}`. `vote(voter, value)` takes 1, -1 or 0.
    `comment(name, body)`. All three are `security definer` with an empty `search_path`; `execute`
    is taken from everyone and given to `anon` for these three only.
  - Errors are short codes (`links`, `length`, `repeated`, `slow`) the page words.
  - An advisory lock per address keeps two calls at once from passing a limit together.
- **`site/feedback.mjs`**: the project's URL and key, the three calls, and the drawing with
  `textContent`. An `IntersectionObserver` starts it. `main.js` gains `data-i18n-placeholder` only
  if the form needs a placeholder; labels are preferred.
- **Checks**, in `tool/site_test.mjs`: the SQL runs in a throwaway PostgreSQL with the roles
  Supabase has, covering SF1 to SF4. Without `initdb` that test is skipped, except on GitHub, where
  the runner has it. The page is tried in Chrome against a fake server, then the real project.

## Alternatives left out

- **Direct table access with policies:** can't count per address nor hide the ids.
- **An edge function:** one more thing to deploy, for what SQL does.
- **The team's VM:** a public service to patch and watch beside Dokploy and the relay.
