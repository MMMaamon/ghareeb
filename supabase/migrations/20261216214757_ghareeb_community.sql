-- Ghareeb requires a separate Supabase project. Only the seven invoker
-- functions at the end are intended for the Data API. Keep gh_private private.
-- Fail before any writes if this is not an unused project. Ignore objects
-- owned by a PostgreSQL extension. Do not bypass this by deleting user data.
do $isolation$
begin
  if exists (select 1 from auth.users) or exists (
    select 1 from pg_catalog.pg_class c
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind in ('r','p','v','m','f')
       and not exists (
         select 1 from pg_catalog.pg_depend dep
          where dep.classid = 'pg_catalog.pg_class'::regclass
            and dep.objid = c.oid and dep.deptype = 'e'
       )
  ) then
    raise exception 'gh_requires_empty_project';
  end if;
end;
$isolation$;
create schema gh_private;
revoke all on schema gh_private from public, anon, authenticated;
grant usage on schema gh_private to authenticated;

-- Keep an opaque binding to the originally verified number. The clear number
-- stays in Auth. Use a per-installation random pepper, never a client secret.
create table gh_private.binding_key (
  singleton boolean primary key default true check (singleton),
  pepper text not null default (gen_random_uuid()::text || gen_random_uuid()::text)
);
insert into gh_private.binding_key default values;
create sequence gh_private.tags start with 1001;

create table gh_private.members (
  id uuid primary key default gen_random_uuid(),
  account_id uuid unique not null references auth.users(id) on delete cascade,
  phone_binding bytea not null unique,
  name text unique not null,
  avatar integer not null check (avatar between 0 and 7),
  created_at timestamptz not null default now(),
  suspended_at timestamptz
);
-- No public route creates a moderator. Provision by member ID, out of band.
create table gh_private.moderators (
  member_id uuid primary key references gh_private.members on delete cascade
);

create table gh_private.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references gh_private.members on delete cascade,
  topic text not null check (topic in ('work','relations','mind','money','life')),
  kind text not null check (kind in ('ask','story','reply')),
  body text not null check (char_length(body) between 1 and 1200),
  parent_id uuid references gh_private.posts on delete cascade,
  created_at timestamptz not null default now(),
  hidden_at timestamptz,
  check ((kind = 'reply') = (parent_id is not null))
);
create index posts_by_member on gh_private.posts (author_id, created_at desc);
create index posts_by_thread on gh_private.posts (parent_id, created_at desc, id desc);
create table gh_private.votes (
  post_id uuid not null references gh_private.posts on delete cascade,
  voter_id uuid not null references gh_private.members on delete cascade,
  primary key (post_id, voter_id)
);
create index votes_by_member on gh_private.votes (voter_id);
create table gh_private.blocks (
  from_id uuid not null references gh_private.members on delete cascade,
  to_id uuid not null references gh_private.members on delete cascade,
  primary key (from_id, to_id),
  check (from_id <> to_id)
);
create index blocks_by_target on gh_private.blocks (to_id);
create table gh_private.reports (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references gh_private.posts on delete cascade,
  reporter_id uuid not null references gh_private.members on delete cascade,
  reason text not null check (char_length(reason) between 1 and 200),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  unique (post_id, reporter_id)
);
create index reports_queue on gh_private.reports (created_at, id) where resolved_at is null;
create index reports_by_member on gh_private.reports (reporter_id, created_at);
-- Decision metadata is retained independently, never a copy of the text,
-- reporter, phone, Auth ID or date of birth.
create table gh_private.decisions (
  report_id uuid primary key,
  moderator_id uuid not null,
  action text not null check (action in ('hide','dismiss','suspend')),
  decided_at timestamptz not null default now()
);

alter table gh_private.members enable row level security;
alter table gh_private.moderators enable row level security;
alter table gh_private.posts enable row level security;
alter table gh_private.votes enable row level security;
alter table gh_private.blocks enable row level security;
alter table gh_private.reports enable row level security;
alter table gh_private.decisions enable row level security;
alter table gh_private.binding_key enable row level security;
-- No permissive policies. Access only via bounded, caller-checked RPCs.
revoke all on all tables in schema gh_private from public, anon, authenticated;
revoke all on all sequences in schema gh_private from public, anon, authenticated;

create function gh_private.phone_binding() returns bytea
language plpgsql stable set search_path = '' as $$
declare binding bytea;
begin
  select sha256(convert_to(k.pepper || ':' || ltrim(u.phone, '+'), 'UTF8'))
    into binding
    from auth.users u cross join gh_private.binding_key k
   where u.id = auth.uid() and u.phone_confirmed_at is not null
     and u.phone ~ '^[+]?[1-9][0-9]{6,14}$'
     and u.deleted_at is null and u.is_anonymous is not true
     and (u.banned_until is null or u.banned_until <= now());
  if binding is null then raise exception 'gh_phone'; end if;
  return binding;
end;
$$;

-- A row lock serializes quota checks and toggles for the same member.
create function gh_private.actor() returns uuid
language plpgsql set search_path = '' as $$
declare m gh_private.members;
begin
  select * into m from gh_private.members where account_id = auth.uid() for update;
  if m.id is null then raise exception 'gh_forbidden'; end if;
  if m.suspended_at is not null then raise exception 'gh_suspended'; end if;
  if m.phone_binding <> gh_private.phone_binding() then raise exception 'gh_phone'; end if;
  return m.id;
end;
$$;

create function gh_private.join_persona(p_birth date, p_avatar int, p_alias text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  binding bytea := gh_private.phone_binding();
  aliases constant text[] := array[
    'بومة الليل','ثعلب فضولي','قط هادئ','دب دافئ',
    'بطريق مسافر','أرنب حالم','ضفدع مرح','باندا شارد'
  ];
  today date := (now() at time zone 'UTC')::date;
begin
  if p_birth is null or not isfinite(p_birth)
    or p_birth > (today - interval '18 years')::date
    or p_birth < (today - interval '120 years')::date then
    raise exception 'gh_age';
  end if;
  if p_avatar is null or p_avatar not between 0 and 7
    or p_alias is distinct from aliases[p_avatar + 1] then
    raise exception 'gh_invalid';
  end if;
  insert into gh_private.members (account_id, phone_binding, name, avatar)
    values (auth.uid(), binding, p_alias || ' ' || nextval('gh_private.tags')::text, p_avatar)
    on conflict do nothing;
  if not found then raise exception 'gh_taken'; end if;
end;
$$;

-- NFKC handles presentation forms. Arabic and Persian digits, invisible
-- controls, elongation, common substitutions and separated letters normalize
-- before screening. These are heuristics; reports remain necessary.
create function gh_private.checked_text(raw text, max_len int) returns text
language plpgsql immutable set search_path = '' as $$
declare
  body text;
  plain text;
  compact text;
begin
  if raw is null or char_length(raw) > max_len then raise exception 'gh_invalid'; end if;
  body := btrim(regexp_replace(normalize(raw, NFKC), U&'[\200B-\200F\202A-\202E\2060-\206F\FEFF]', '', 'g'), E' \t\r\n');
  if char_length(body) not between 1 and max_len then raise exception 'gh_invalid'; end if;
  plain := translate(lower(body), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹أإآٱىؤئةکگپچ',
                                   '01234567890123456789اااايويهككبت');
  plain := regexp_replace(plain collate "C", '[ـً-ٰٟۖ-ۭ]', '', 'g');
  if plain collate "C" !~ '[ء-يa-z0-9]' then raise exception 'gh_invalid'; end if;
  if plain ~ '(@|https?[[:space:]]*:|www[.]|[.]((com|net|org|io|me|ly|co|eg|app|dev|info|link|xyz))([^a-z]|$)|([0-9][[:space:]()_.+/-]*){7})'
    then raise exception 'gh_contact'; end if;
  compact := regexp_replace(plain collate "C", '[^ء-يa-z]', '', 'g');
  compact := regexp_replace(compact, '(.)\1+', '\1', 'g');
  if compact ~ '(كسمك|كسامك|كسمامك|ابنمتناك|متناك|ابنوسخه|ابنالوسخه|ابنشرموطه|شرموط|ياعرص|ياخول|قحبه|ياحمار|ياكلب|ياغبي|يابهيم|يامغفل|ياوسخ|يازباله|ياحقير|ياحيوان|يلعنابوك|يلعنامك|ياعبيط|fuckyou|bitch)'
    or plain collate "C" ~ '(^|[^ء-ي])(خول|عرص|غبي|حقير|وسخ|عبيط|بضان|احا|ابن الكلب)([^ء-ي]|$)'
    then raise exception 'gh_abuse'; end if;
  return body;
end;
$$;

-- Content hidden by moderation and all descendants of a hidden thread
-- disappear together, including from reputation calculations.
create view gh_private.live_posts with (security_invoker = true) as
  select p.* from gh_private.posts p
    join gh_private.members a on a.id = p.author_id
    left join gh_private.posts root on root.id = p.parent_id
    left join gh_private.members creator on creator.id = root.author_id
   where p.hidden_at is null and a.suspended_at is null
     and root.hidden_at is null and creator.suspended_at is null;

create function gh_private.connected(a uuid, b uuid) returns boolean
language sql stable set search_path = '' as $$
  select not exists (
    select 1 from gh_private.blocks
     where (from_id = a and to_id = b) or (from_id = b and to_id = a)
  );
$$;

-- Reuse visibility checks for replies, votes, reports and feed.
create function gh_private.visible(viewer uuid, target uuid)
returns gh_private.live_posts language sql stable set search_path = '' as $$
  select p.* from gh_private.live_posts p
   where p.id = target
     and gh_private.connected(viewer, p.author_id)
     and (p.parent_id is null or exists (
       select 1 from gh_private.posts root
        where root.id = p.parent_id and gh_private.connected(viewer, root.author_id)
     ));
$$;

create function gh_private.publish(p_topic text, p_kind text, p_body text, p_parent uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := gh_private.actor();
  clean text := gh_private.checked_text(p_body, 1200);
  root gh_private.live_posts;
  chosen_topic text := p_topic;
  is_new boolean;
  quota integer;
begin
  if p_kind = 'reply' then
    root := gh_private.visible(actor, p_parent);
    if root.id is null or root.parent_id is not null then raise exception 'gh_missing'; end if;
    chosen_topic := root.topic;
  elsif p_kind is null or p_kind not in ('ask','story') or p_parent is not null
     or p_topic is null or p_topic not in ('work','relations','mind','money','life') then
    raise exception 'gh_invalid';
  end if;
  select created_at > now() - interval '7 days' into is_new
    from gh_private.members where id = actor;
  quota := case when p_parent is null then (case when is_new then 3 else 30 end)
                else (case when is_new then 10 else 100 end) end;
  if (select count(*) from gh_private.posts p
       where p.author_id = actor and p.created_at > now() - interval '24 hours'
         and (p.parent_id is null) = (p_parent is null)) >= quota then
    raise exception 'gh_limit';
  end if;
  insert into gh_private.posts(author_id, topic, kind, body, parent_id)
  values (actor, chosen_topic, p_kind, clean, p_parent);
end;
$$;

create function gh_private.vote(p_post uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := gh_private.actor();
  target gh_private.live_posts := gh_private.visible(actor, p_post);
begin
  if target.id is null then raise exception 'gh_missing'; end if;
  if target.author_id = actor then raise exception 'gh_forbidden'; end if;
  delete from gh_private.votes where post_id = target.id and voter_id = actor;
  if not found then insert into gh_private.votes values (target.id, actor); end if;
end;
$$;

create function gh_private.block_member(p_member uuid, p_blocked boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare actor uuid := gh_private.actor();
begin
  if p_member = actor or p_blocked is null then raise exception 'gh_forbidden'; end if;
  if not exists (select 1 from gh_private.members where id = p_member) then
    raise exception 'gh_missing';
  end if;
  if p_blocked then
    if (select count(*) from gh_private.blocks where from_id = actor) >= 500 then
      raise exception 'gh_limit';
    end if;
    insert into gh_private.blocks values (actor, p_member) on conflict do nothing;
  else
    delete from gh_private.blocks where from_id = actor and to_id = p_member;
  end if;
end;
$$;

create function gh_private.report(p_post uuid, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := gh_private.actor();
  target gh_private.live_posts := gh_private.visible(actor, p_post);
  reason_text text := btrim(p_reason, E' \t\n\r');
begin
  if target.id is null then raise exception 'gh_missing'; end if;
  if target.author_id = actor then raise exception 'gh_forbidden'; end if;
  if reason_text is null or char_length(reason_text) not between 1 and 200 then
    raise exception 'gh_invalid';
  end if;
  if (select count(*) from gh_private.reports where reporter_id = actor
        and created_at > now() - interval '24 hours') >= 30 then raise exception 'gh_limit'; end if;
  insert into gh_private.reports(post_id, reporter_id, reason)
  values (target.id, actor, reason_text) on conflict (post_id,reporter_id) do nothing;
  if not found then raise exception 'gh_duplicate'; end if;
end;
$$;

create function gh_private.review(p_report uuid, p_action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := gh_private.actor();
  target uuid;
  author uuid;
begin
  if not exists (select 1 from gh_private.moderators where member_id = actor) then
    raise exception 'gh_forbidden';
  end if;
  if p_action is null or p_action not in ('hide','dismiss','suspend') then
    raise exception 'gh_invalid';
  end if;
  select p.id, p.author_id into target, author
    from gh_private.reports r join gh_private.posts p on p.id = r.post_id
   where r.id = p_report and r.resolved_at is null for update of r;
  if target is null then raise exception 'gh_missing'; end if;
  if actor = author then raise exception 'gh_forbidden'; end if;
  if p_action = 'hide' then
    update gh_private.posts set hidden_at = now() where id = target;
  elsif p_action = 'suspend' then
    update gh_private.members set suspended_at = now() where id = author;
  end if;
  update gh_private.reports set resolved_at = now() where id = p_report;
  insert into gh_private.decisions(report_id, moderator_id, action)
    values (p_report, actor, p_action);
end;
$$;

create view gh_private.live_votes with (security_invoker = true) as
  select v.post_id, v.voter_id from gh_private.votes v
    join gh_private.members m on m.id = v.voter_id where m.suspended_at is null;

-- Whitelist returned fields. Never serialize a member or report row wholesale.
create function gh_private.profile(member_id uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'id', m.id, 'name', m.name, 'avatar', m.avatar, 'created_at', m.created_at,
    'points', (select count(*) * 5 from gh_private.live_posts p
      join gh_private.live_votes v on v.post_id = p.id where p.author_id = m.id)
  ) from gh_private.members m where m.id = member_id;
$$;

create function gh_private.state() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  binding bytea := gh_private.phone_binding();
  m gh_private.members;
  is_mod boolean;
  result jsonb;
begin
  select * into m from gh_private.members where account_id = auth.uid();
  if m.id is null then
    return jsonb_build_object('me', null, 'members', '[]'::jsonb, 'posts', '[]'::jsonb,
                              'blocked', '[]'::jsonb, 'reports', '[]'::jsonb, 'moderator', false);
  end if;
  if m.suspended_at is not null then raise exception 'gh_suspended'; end if;
  if m.phone_binding <> binding then raise exception 'gh_phone'; end if;
  is_mod := exists (select 1 from gh_private.moderators where member_id = m.id);

  with roots as materialized (
    select p.* from gh_private.live_posts p where p.parent_id is null
      and gh_private.connected(m.id, p.author_id)
      order by p.created_at desc, p.id desc limit 50
  ), entries as materialized (
    select * from roots
    union all
    select r.* from roots cross join lateral (
      select p.* from gh_private.live_posts p where p.parent_id = roots.id
        and gh_private.connected(m.id, p.author_id)
        order by p.created_at desc, p.id desc limit 20
    ) r
  ), people as (
    select author_id as id from entries union select m.id
  ), pending as (
    select r.id, r.post_id, r.reason, p.body, a.name as author_name, r.created_at
      from gh_private.reports r join gh_private.posts p on p.id = r.post_id
      join gh_private.members a on a.id = p.author_id
    where is_mod and r.resolved_at is null and p.author_id <> m.id
    order by r.created_at, r.id limit 50
  )
  select jsonb_build_object(
    'me', gh_private.profile(m.id),
    'moderator', is_mod,
    'members', (select jsonb_agg(gh_private.profile(id)) from people),
    'blocked', coalesce((select jsonb_agg(gh_private.profile(to_id))
      from gh_private.blocks where from_id = m.id), '[]'::jsonb),
    'reports', coalesce((select jsonb_agg(to_jsonb(pending) order by created_at, id)
      from pending), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(jsonb_build_object(
      'id', p.id, 'author_id', p.author_id, 'topic', p.topic, 'kind', p.kind,
      'body', p.body, 'parent_id', p.parent_id, 'created_at', p.created_at,
      'helpful', x.votes, 'voted', coalesce(x.voted, false)
    ) order by (p.parent_id is null) desc,
      case when p.parent_id is null then p.created_at end desc,
      p.created_at asc, p.id) from entries p cross join lateral (
        select count(*) as votes, bool_or(voter_id = m.id) as voted
          from gh_private.live_votes where post_id = p.id
      ) x), '[]'::jsonb)
  ) into result;
  return result;
end;
$$;

-- Only these entry points are granted. Their private implementations check
-- auth.uid() and current Auth status for every call, ignoring JWT metadata.
create function public.gh_state() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.state();
$$;
create function public.gh_join(p_birth date, p_avatar int, p_alias text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.join_persona(p_birth, p_avatar, p_alias);
$$;
create function public.gh_publish(p_topic text, p_kind text, p_body text, p_parent uuid) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.publish(p_topic, p_kind, p_body, p_parent);
$$;
create function public.gh_vote(p_post uuid) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.vote(p_post);
$$;
create function public.gh_block(p_member uuid, p_blocked boolean) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.block_member(p_member, p_blocked);
$$;
create function public.gh_report(p_post uuid, p_reason text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.report(p_post, p_reason);
$$;
create function public.gh_review(p_report uuid, p_action text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.review(p_report, p_action);
$$;

revoke all on all tables in schema gh_private from public, anon, authenticated;
revoke execute on all functions in schema gh_private from public, anon, authenticated;
grant execute on function gh_private.state(),
  gh_private.join_persona(date, int, text), gh_private.publish(text, text, text, uuid),
  gh_private.vote(uuid), gh_private.block_member(uuid, boolean),
  gh_private.report(uuid, text), gh_private.review(uuid, text) to authenticated;
revoke execute on function public.gh_state(),
  public.gh_join(date, int, text), public.gh_publish(text, text, text, uuid),
  public.gh_vote(uuid), public.gh_block(uuid, boolean),
  public.gh_report(uuid, text), public.gh_review(uuid, text) from public, anon, authenticated;
grant execute on function public.gh_state(),
  public.gh_join(date, int, text), public.gh_publish(text, text, text, uuid),
  public.gh_vote(uuid), public.gh_block(uuid, boolean),
  public.gh_report(uuid, text), public.gh_review(uuid, text) to authenticated;
