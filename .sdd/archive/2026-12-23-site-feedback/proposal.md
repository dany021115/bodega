# Site feedback: proposal

## Why

The user wants to know what people think of Bodega. Most players have no GitHub account, so the
issues page doesn't tell.

## What

- A section "What do you think of Bodega?" on the website, between Privacy and Download: like and
  dislike with their totals, a form with an optional name and a comment, and the newest comments.
- One Supabase migration in `site/supabase/migrations/`, applied to the user's new project. It
  makes the tables, the three functions the page calls, and every rule.
- The page's privacy text says what is now stored.

## Impact

- **The page** talks to one more host, the user's Supabase project, and only when the section is
  about to be seen. Without it, the section hides and the rest works.
- **The app** doesn't change. No version bump, no release.
- **The user** creates the project and gives its URL and publishable key, both public by design.
  They hide bad comments in the panel.
- **Cost:** none on the free plan. After a week with almost no visits it pauses, and the user
  resumes it from the panel.

## Not included

- Approval before publishing, replies, accounts, email notices, a CAPTCHA. If spam gets through the
  limits, a CAPTCHA is the next step.
