// Likes and comments (.sdd/archive/2026-12-23-site-feedback), kept in Bodega's Supabase project.
// The key is public by design: the migration in supabase/ holds every rule. Never the secret
// one here. With no `url`, or when it doesn't answer, the section is hidden.
const server = {
  url: 'https://rbtavsmkdyvoauxncbph.supabase.co',
  key: 'sb_publishable_8t0SmrLnRqlbYlZkx_nY3g_Bne8J4G4',
};

const section = document.getElementById('feedback');
const form = section.querySelector('form');
const list = section.querySelector('.comments');
const send = form.querySelector('button');
const votes = [...section.querySelectorAll('[data-vote]')];
let comments = [];
let mine = 0;

/// Runs one of the database's functions. A refusal throws its reason.
async function call(name, args = {}) {
  const response = await fetch(`${server.url}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: { apikey: server.key, 'Content-Type': 'application/json' },
    body: JSON.stringify(args),
    signal: AbortSignal.timeout(10000),
  });
  const answer = await response.json();
  if (!response.ok) throw new Error(answer.message);
  return answer;
}

/// This browser's random number, made at the first vote.
function voter() {
  let id = localStorage.getItem('voter');
  if (!id) localStorage.setItem('voter', (id = crypto.randomUUID()));
  return id;
}

/// Shows one of the messages under the form or the votes, already in the
/// page's language; none without [what].
function say(place, what) {
  const lines = [...section.querySelectorAll(`[data-status="${place}"] [data-said]`)];
  const line = lines.find((l) => l.dataset.said === what) ?? lines.find((l) => l.dataset.said === 'later');
  for (const l of lines) l.hidden = !what || l !== line;
}

function draw() {
  const lang = document.documentElement.lang;
  const anonymous = section.querySelector('[data-anonymous]').textContent;
  // Text, never HTML: anyone can write here.
  list.replaceChildren(
    ...comments.map(({ name, body, at }) => {
      const item = document.createElement('li');
      const [who, when, said] = ['b', 'time', 'p'].map((tag) => document.createElement(tag));
      who.textContent = name || anonymous;
      when.dateTime = at;
      when.textContent = new Date(at).toLocaleDateString(lang, { day: 'numeric', month: 'short', year: 'numeric' });
      said.textContent = body;
      item.append(who, when, said);
      return item;
    }),
  );
  section.querySelector('.none').hidden = comments.length > 0;
}

function show(answer) {
  ({ comments, mine } = answer);
  for (const button of votes) {
    const value = Number(button.dataset.vote);
    button.setAttribute('aria-pressed', String(value === mine));
    button.querySelector('b').textContent = value === 1 ? answer.up : answer.down;
  }
  draw();
}

for (const button of votes) {
  button.addEventListener('click', async () => {
    const value = Number(button.dataset.vote);
    for (const b of votes) b.disabled = true;
    try {
      show(await call('vote', { voter_id: voter(), choice: value === mine ? 0 : value }));
      say('vote');
    } catch (error) {
      say('vote', error.message);
    }
    for (const b of votes) b.disabled = false;
    button.focus();
  });
}

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  send.disabled = true;
  try {
    const { author, words } = Object.fromEntries(new FormData(form));
    comments = [await call('comment', { author, words }), ...comments].slice(0, 50);
    draw();
    form.reset();
    say('comment', 'sent');
  } catch (error) {
    say('comment', error.message);
  }
  send.disabled = false;
});

if (server.url) {
  const parts = [section, document.querySelector('a[href="#feedback"]').parentElement];
  for (const part of parts) part.hidden = false;
  // Asked for only when the reader gets near it.
  new IntersectionObserver(
    async ([entry], observer) => {
      if (!entry.isIntersecting) return;
      observer.disconnect();
      try {
        const id = localStorage.getItem('voter');
        show(await call('feedback', id ? { voter_id: id } : {}));
      } catch {
        for (const part of parts) part.hidden = true;
      }
    },
    { rootMargin: '600px' },
  ).observe(section);
  new MutationObserver(draw).observe(document.documentElement, { attributeFilter: ['lang'] });
}
