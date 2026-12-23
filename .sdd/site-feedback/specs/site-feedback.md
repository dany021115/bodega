# Spec: the website's feedback

## SF1 Likes and dislikes

- Two buttons, like and dislike, each with its total. The visitor's own choice is marked
  (`aria-pressed`).
- Pressing the other one changes the vote; pressing the same one removes it.
- One vote per browser, by a random id kept in its `localStorage`, made at the first vote or
  comment, not on arrival.

Scenarios:

- Voting twice with the same id counts once. Changing it moves one from one total to the other.

## SF2 Comments

- A form: a name, optional, up to 30 characters, and a comment, from 3 to 500.
- A comment is public at once. The page shows the newest 50, each with its name ("Anonymous" when
  empty), its date in the page's language, and its text as written, line breaks included.
- Names and comments are drawn as text, never as HTML.
- After sending, the form empties and says so, and the comment is first in the list.

Scenarios:

- `<img src=x onerror=alert(1)>` is shown as those characters.
- A comment of 2 or 501 characters is refused, by the page and by the database.

## SF3 Rules against abuse, in the database

- **No links** in the name or the comment: `://`, `www.` or a word ending in a common domain such
  as `.com`. Control and text-direction characters are removed.
- **Limits:** from one address, 5 comments and 30 votes an hour; from everyone, 60 comments an
  hour. The same text is refused if it was already sent in the last day.
- **The caller's address** is taken from a header the caller can't forge, checked on the real
  project.
- **Direct access:** none. The public key can only run `feedback`, `vote` and `comment`. It can't
  read or write a table, and no answer has an id, a hash or a hidden comment.

Scenarios:

- As `anon`, `select`, `insert`, `update` and `delete` on every table fail, and so does running any
  other function of ours.
- The sixth comment of an hour from one address is refused, whatever ids it uses.

## SF4 The user's control

- In the panel's table editor, turning on a comment's `hidden` takes it off the page. Deleting it
  works too.

## SF5 Privacy

- Stored for good: the vote with the browser's random id; the comment, its name and its date, with
  nothing that links it to the vote or to an address.
- Stored for a day, for the limits: a hash of the address with a secret made in the database. Older
  rows are deleted at the next vote or comment.
- `privacySite` says so in both languages, and that Supabase keeps it. The page keeps no cookies
  and no analytics.
- The section says, by the button, that the comment is public.
- The request goes out only when the section is near the screen.

## SF6 Look, languages and failure

- The design's own styles, in English and Spanish, form labels and messages included. It reads at
  360 px, by keyboard, and with AA contrast. Results are announced (`role="status"`).
- If the server doesn't answer, is paused or is not set up, the section and its links are hidden.
- A refusal says what to do: too many, no links, too short, already sent, or try later. What was
  written stays in the form.

## SF7 The page's rules (amends the landing's LP5)

- Allowed hosts gain the project's URL, exactly. Still no script, style, font or image from another
  host: plain `fetch`, no Supabase library.
- No secret key is in the repo: a check fails on `sb_secret_` or `service_role`.
