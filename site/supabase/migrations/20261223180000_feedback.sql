-- The website's likes and comments (.sdd/site-feedback). Applied with
-- `supabase db push --workdir site`; running it again changes no data. A later
-- change is a new migration beside this one.
--
-- The page's key is public, so every rule is here. Visitors can only run
-- feedback(), vote() and comment(). To take a comment off the page, turn on its
-- `hidden` in the table editor.

create schema if not exists private;
revoke all on schema private from public;

-- One secret, so that a hash of an address can't be guessed back.
create table if not exists private.salt (
  id int primary key default 1 check (id = 1),
  value text not null default gen_random_uuid()::text || gen_random_uuid()::text
);
insert into private.salt default values on conflict do nothing;

-- Who voted or commented lately, for the limits. Kept one day.
create table if not exists private.hits (
  who text not null,
  kind text not null,
  at timestamptz not null default now()
);
create index if not exists hits_at on private.hits (at);

create table if not exists public.votes (
  voter uuid primary key,
  value smallint not null check (value in (1, -1))
);

create table if not exists public.comments (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) <= 30),
  body text not null check (char_length(body) between 3 and 500),
  hidden boolean not null default false,
  at timestamptz not null default now()
);
create index if not exists comments_at on public.comments (at desc);

-- No policies: the public key reads and writes nothing directly.
alter table public.votes enable row level security;
alter table public.comments enable row level security;
revoke all on public.votes, public.comments from public, anon, authenticated;

-- Counts this call against the hour's limits, or refuses it as 'slow'.
create or replace function private.count_hit(hit text, each int, everyone int)
returns void language plpgsql security definer set search_path = '' as $$
declare
  headers json := coalesce(nullif(current_setting('request.headers', true), ''), '{}')::json;
  -- Cloudflare, in front of Supabase, sets the first one itself.
  address text := coalesce(
    headers ->> 'cf-connecting-ip',
    split_part(headers ->> 'x-forwarded-for', ',', 1),
    '');
  caller text := encode(sha256(convert_to(
    (select s.value from private.salt s) || address, 'UTF8')), 'hex');
begin
  -- One at a time, so that two calls at once can't pass a limit together.
  perform pg_advisory_xact_lock(hashtext('bodega ' || hit));
  delete from private.hits h where h.at < now() - interval '1 day';
  if (select count(*) >= everyone or count(*) filter (where h.who = caller) >= each
      from private.hits h
      where h.kind = hit and h.at > now() - interval '1 hour') then
    raise exception 'slow';
  end if;
  insert into private.hits (who, kind) values (caller, hit);
end $$;

-- A visitor's text without control or text-direction characters.
create or replace function private.clean(written text)
returns text language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(
    regexp_replace(coalesce(written, ''),
      '[\u0001-\u0009\u000B-\u001F\u007F-\u009F\u200B\u200E\u200F\u202A-\u202E\u2060-\u2069\uFEFF]', '', 'g'),
    '\n{3,}', E'\n\n', 'g'), E' \n')
$$;

-- The totals, [voter_id]'s own vote (0 with none) and the newest comments.
create or replace function public.feedback(voter_id uuid default null)
returns json language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'up', (select count(*) from public.votes v where v.value = 1),
    'down', (select count(*) from public.votes v where v.value = -1),
    'mine', coalesce((select v.value from public.votes v where v.voter = voter_id), 0),
    'comments', (
      select coalesce(json_agg(json_build_object('name', c.name, 'body', c.body, 'at', c.at)
                               order by c.at desc, c.id desc), '[]')
      from (select * from public.comments where not hidden
            order by at desc, id desc limit 50) c))
$$;

-- A like (1), a dislike (-1) or neither (0). Answers as feedback() does.
create or replace function public.vote(voter_id uuid, choice int)
returns json language plpgsql security definer set search_path = '' as $$
begin
  if voter_id is null or choice is null or choice not in (1, -1, 0) then
    raise exception 'vote';
  end if;
  perform private.count_hit('vote', 30, 1000);
  if choice = 0 then
    delete from public.votes v where v.voter = voter_id;
  else
    insert into public.votes (voter, value) values (voter_id, choice)
      on conflict (voter) do update set value = excluded.value;
  end if;
  return public.feedback(voter_id);
end $$;

-- A comment, public at once. Answers it as it was kept.
create or replace function public.comment(author text, words text)
returns json language plpgsql security definer set search_path = '' as $$
declare
  who text := replace(private.clean(author), E'\n', ' ');
  said text := private.clean(words);
  kept public.comments;
begin
  if char_length(who) > 30 or char_length(said) not between 3 and 500 then
    raise exception 'length';
  end if;
  if who || ' ' || said ~* '(://|www\.|\m[a-z0-9-]+\.(com|net|org|io|co|gg|ru|xyz|info|link|site|online|shop|top|cc|ly)\M)' then
    raise exception 'links';
  end if;
  if exists (select from public.comments c
             where lower(c.body) = lower(said) and c.at > now() - interval '1 day') then
    raise exception 'repeated';
  end if;
  perform private.count_hit('comment', 5, 60);
  insert into public.comments (name, body) values (who, said) returning * into kept;
  return json_build_object('name', kept.name, 'body', kept.body, 'at', kept.at);
end $$;

-- Supabase lets the public key run every new function: only these three.
revoke all on all functions in schema private from public, anon, authenticated;
revoke all on function public.feedback(uuid), public.vote(uuid, int), public.comment(text, text)
  from public, anon, authenticated;
grant execute on function public.feedback(uuid), public.vote(uuid, int), public.comment(text, text)
  to anon;
