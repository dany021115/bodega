# Site feedback: tasks

- [x] **T1 The database.** `site/supabase/migrations/20261223180000_feedback.sql`, and its test in a throwaway PostgreSQL: SF1 to SF4,
  the hour's limits and the day's clean-up included.
- [x] **T2 The section.** HTML, styles, `feedback.mjs` and both languages (SF1, SF2, SF6).
- [x] **T3 Privacy and page rules.** `privacySite`, the allowed host, the secret-key check, and the
  landing spec's dated note (SF5, SF7).
- [x] **T4 In Chrome, with a fake server:** voting, commenting, each refusal, HTML shown as text,
  the server down; 1440 and 360 px, both languages.
- [x] **T5 (user) The project.** Create it in Supabase, sign the `supabase` tool in to its account,
  and give the publishable key. The migration is applied with `supabase db push` (the user's
  choice of 2026-12-23, instead of the SQL editor). Never the secret one.
- [x] **T6 On the real project:** the three calls from the page, the tables closed to the public
  key, and which address header can't be forged. *Done 2026-12-23:* a forged
  `cf-connecting-ip` is refused with 403, and other forged headers change nothing. The one test
  comment is hidden.
- [x] **T7 Pull request,** after the user's go. *PR #72, live and verified 2026-12-23.*
