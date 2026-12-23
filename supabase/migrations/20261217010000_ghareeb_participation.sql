-- API v2. Apply atomically after the two original migrations.
-- Calendar days for the multi-account service all use UTC. A single-device
-- GHAREEB_DEMO never writes to these tables, including on first login.
do $guard$
begin
  if pg_catalog.to_regprocedure('public.gh_instance()') is null or
     pg_catalog.to_regprocedure('gh_private.state()') is null or
     pg_catalog.to_regclass('gh_private.members') is null then
    raise exception 'gh_instance_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":1}'::jsonb) is not true or
     (public.gh_instance()->>'instance_id')::uuid is null then
    raise exception 'gh_instance_required';
  end if;
end
$guard$;

alter table gh_private.members add column discoverable boolean not null default false;

-- The seven stable option sets mirror lib/scenarios/catalog.dart. The app
-- localizes their labels. New, sensitive prompts must never opt in by default.
create table gh_private.scenarios (
  slot int primary key check (slot between 0 and 6),
  id text unique not null,
  choices text[] not null,
  comparable boolean not null default false
);
insert into gh_private.scenarios(slot, id, choices, comparable) values
  (0, 'outing',       '{change,ask,pair}',    true),
  (1, 'apology',      '{message,call,meet}',  true),
  (2, 'time',         '{shorten,later,walk}', true),
  (3, 'credit',       '{name,together,write}',true),
  (4, 'privacy',      '{keep,ask,retake}',    true),
  (5, 'disagreement', '{scene,swap,change}',  true),
  (6, 'weekend',      '{cafe,split,home}',    true);

create table gh_private.answers (
  day_id date not null check (isfinite(day_id)),
  author_id uuid not null references gh_private.members on delete cascade,
  slot int generated always as (((day_id - date '2026-12-17') % 7 + 7) % 7)
    stored references gh_private.scenarios(slot),
  option_id text not null,
  note text not null default '' check (char_length(note) <= 280),
  created_at timestamptz not null default now(),
  hidden_at timestamptz,
  primary key(day_id, author_id)
);
create index answers_by_author on gh_private.answers(author_id, day_id desc);
create index visible_answers_by_day on gh_private.answers(day_id, created_at desc, author_id)
  where hidden_at is null;

-- Foreign keys retain the link to a real post/reply OR one daily answer.
-- Cascading deletes remove its impacts. One key per sender prevents duplicates.
create table gh_private.impacts (
  sender_id uuid not null references gh_private.members on delete cascade,
  post_id uuid references gh_private.posts on delete cascade,
  answer_day date,
  answer_author uuid,
  kind text not null check (kind in ('understood','perspective','laughter','support','relief')),
  created_at timestamptz not null default now(),
  foreign key (answer_day, answer_author) references gh_private.answers on delete cascade,
  check ((answer_day is null) = (answer_author is null)),
  check ((answer_day is null) <> (post_id is null)),
  check (sender_id <> answer_author),
  unique nulls not distinct (sender_id, post_id, answer_day, answer_author)
);
create index impacts_by_post on gh_private.impacts(post_id, created_at) where post_id is not null;
create index impacts_by_answer on gh_private.impacts(answer_author, answer_day, created_at)
  where answer_day is not null;

-- Both kinds of report share quota, reviewer controls and decision history.
alter table gh_private.reports
  alter column post_id drop not null,
  add column answer_day date,
  add column answer_author uuid,
  add foreign key (answer_day, answer_author) references gh_private.answers on delete cascade,
  add check ((answer_day is null) = (answer_author is null)),
  add constraint one_report_target check ((answer_day is null) <> (post_id is null)),
  add unique (answer_day, answer_author, reporter_id);

alter table gh_private.scenarios enable row level security;
alter table gh_private.answers enable row level security;
alter table gh_private.impacts enable row level security;

create view gh_private.live_answers with (security_invoker = true) as
  select a.* from gh_private.answers a join gh_private.members m on m.id = a.author_id
   where a.hidden_at is null and m.suspended_at is null;

-- No old-day lookup by arbitrary ID. A caller who has not answered today
-- cannot use "report" or "impact" to probe who answered, even by guessing IDs.
create function gh_private.visible_answer(viewer uuid, target text)
returns gh_private.live_answers language sql stable set search_path = '' as $$
  select a.* from gh_private.live_answers a
   where a.day_id = (now() at time zone 'UTC')::date
     and to_char(a.day_id, 'YYYY-MM-DD') || ':' || a.author_id::text = target
     and gh_private.connected(viewer, a.author_id)
     and exists (select 1 from gh_private.answers mine
                  where mine.day_id = a.day_id and mine.author_id = viewer);
$$;

create function gh_private.answer_scenario(p_day date, p_option text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  clean text;
begin
  if p_day is distinct from (now() at time zone 'UTC')::date then
    raise exception 'gh_day';
  end if;
  if not exists (select 1 from gh_private.scenarios
                  where slot = ((p_day - date '2026-12-17') % 7 + 7) % 7
                    and (p_option = 'other' or p_option = any(choices))) then
    raise exception 'gh_invalid';
  end if;
  clean := case when p_note = '' then '' else gh_private.checked_text(p_note, 280) end;
  insert into gh_private.answers(day_id, author_id, option_id, note)
    values (p_day, who, p_option, clean) on conflict do nothing;
  if not found and not exists (select 1 from gh_private.answers
      where day_id = p_day and author_id = who and option_id = p_option and note = clean) then
    raise exception 'gh_answered';
  end if;
end;
$$;

create function gh_private.discovery(p_enabled boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare who uuid := gh_private.actor();
begin
  if p_enabled is null then raise exception 'gh_invalid'; end if;
  update gh_private.members set discoverable = p_enabled where id = who;
end;
$$;

create function gh_private.set_impact(p_target text, p_kind text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  answer gh_private.live_answers;
  post gh_private.live_posts;
  owner_id uuid;
begin
  if p_kind is not null and p_kind not in
      ('understood','perspective','laughter','support','relief') then
    raise exception 'gh_invalid';
  end if;
  if p_target like 'scenario:%' then
    answer := gh_private.visible_answer(who, substr(p_target, 10));
    owner_id := answer.author_id;
  elsif p_target ~ '^(post|reply):[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
    post := gh_private.visible(who, split_part(p_target, ':', 2)::uuid);
    if (post.parent_id is null) = (p_target like 'post:%') then
      owner_id := post.author_id;
    end if;
  else
    raise exception 'gh_invalid';
  end if;
  if owner_id is null then raise exception 'gh_missing'; end if;
  if owner_id = who then raise exception 'gh_forbidden'; end if;
  if p_kind is null then
    delete from gh_private.impacts i where i.sender_id = who
      and (i.post_id = post.id or (i.answer_day, i.answer_author) =
                                   (answer.day_id, answer.author_id));
  else
    insert into gh_private.impacts as i(sender_id, post_id, answer_day, answer_author, kind)
      values (who, post.id, answer.day_id, answer.author_id, p_kind)
      on conflict (sender_id, post_id, answer_day, answer_author) do update
        set kind = excluded.kind, created_at = now() where i.kind <> excluded.kind;
  end if;
end;
$$;

create function gh_private.report_scenario(p_answer text, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  answer gh_private.live_answers := gh_private.visible_answer(who, p_answer);
  reason_text text := btrim(p_reason, E' \t\n\r');
begin
  if answer.author_id is null then raise exception 'gh_missing'; end if;
  if answer.author_id = who then raise exception 'gh_forbidden'; end if;
  if reason_text is null or char_length(reason_text) not between 1 and 200 then
    raise exception 'gh_invalid';
  end if;
  if (select count(*) from gh_private.reports where reporter_id = who
        and created_at > now() - interval '24 hours') >= 30 then raise exception 'gh_limit'; end if;
  insert into gh_private.reports(answer_day, answer_author, reporter_id, reason)
    values (answer.day_id, answer.author_id, who, reason_text) on conflict do nothing;
  if not found then raise exception 'gh_duplicate'; end if;
end;
$$;

create or replace function gh_private.review(p_report uuid, p_action text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  item gh_private.reports;
  author uuid;
begin
  if not exists (select 1 from gh_private.moderators where member_id = who) then
    raise exception 'gh_forbidden';
  end if;
  if p_action is null or p_action not in ('hide','dismiss','suspend') then
    raise exception 'gh_invalid';
  end if;
  select * into item from gh_private.reports
    where id = p_report and resolved_at is null for update;
  if not found then raise exception 'gh_missing'; end if;
  author := coalesce(item.answer_author, (select author_id from gh_private.posts where id = item.post_id));
  if who = author then raise exception 'gh_forbidden'; end if;
  if p_action = 'hide' then
    if item.post_id is not null then
      update gh_private.posts set hidden_at = now() where id = item.post_id;
    else
      update gh_private.answers set hidden_at = now()
        where day_id = item.answer_day and author_id = item.answer_author;
    end if;
  elsif p_action = 'suspend' then
    update gh_private.members set suspended_at = now() where id = author;
  end if;
  update gh_private.reports set resolved_at = now() where id = p_report;
  insert into gh_private.decisions(report_id, moderator_id, action)
    values (p_report, who, p_action);
end;
$$;

-- Look up current eligibility on every read. Hidden content, suspended
-- authors/senders and either direction of a block cannot contribute.
create view gh_private.live_impacts with (security_invoker = true) as
  select i.sender_id, p.author_id, i.kind, i.created_at,
         case when p.parent_id is null then 'post:' else 'reply:' end || p.id::text as target
    from gh_private.impacts i
    join gh_private.live_posts p on p.id = i.post_id
    join gh_private.members s on s.id = i.sender_id
    left join gh_private.posts root on root.id = p.parent_id
   where s.suspended_at is null and gh_private.connected(i.sender_id, p.author_id)
     and (root.id is null or (gh_private.connected(i.sender_id, root.author_id)
                              and gh_private.connected(p.author_id, root.author_id)))
  union all
  select i.sender_id, a.author_id, i.kind, i.created_at,
         'scenario:' || to_char(a.day_id, 'YYYY-MM-DD') || ':' || a.author_id::text
    from gh_private.impacts i
    join gh_private.live_answers a on a.day_id = i.answer_day and a.author_id = i.answer_author
    join gh_private.members s on s.id = i.sender_id
   where s.suspended_at is null and gh_private.connected(i.sender_id, a.author_id);

create function gh_private.impact_summary(viewer uuid)
returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(kind order by people desc, tie), '[]'::jsonb) from (
    select kind, count(distinct sender_id) as people,
           array_position(array['understood','perspective','laughter','support','relief'], kind) as tie
      from gh_private.live_impacts
     where author_id = viewer and created_at between now() - interval '720 hours' and now()
     group by kind having count(distinct sender_id) >= 3
     order by people desc, tie limit 3
  ) qualified;
$$;

-- Compare the latest mutually comparable occurrence of each different
-- situation. No free text, reactions, ranks or disagreement choices leave here.
create function gh_private.suggestions(viewer uuid, today date)
returns jsonb language sql stable set search_path = '' as $$
  with paired as (
    select distinct on (peer.author_id, mine.slot)
      peer.author_id as member_id, mine.day_id, mine.option_id, mine.option_id = peer.option_id as agreed
    from gh_private.live_answers mine
      join gh_private.scenarios sc on sc.slot = mine.slot and sc.comparable
      join gh_private.live_answers peer on peer.day_id = mine.day_id and peer.author_id <> viewer
      join gh_private.members m on m.id = peer.author_id and m.discoverable
    where mine.author_id = viewer and mine.day_id between today - 29 and today
      and mine.option_id = any(sc.choices) and peer.option_id = any(sc.choices)
      and gh_private.connected(viewer, peer.author_id)
      and exists (select 1 from gh_private.members where id = viewer and discoverable)
    order by peer.author_id, mine.slot, mine.day_id desc
  ), eligible as (
    select member_id,
           (array_agg(day_id order by day_id desc) filter (where agreed))[1] as agreed_day,
           (array_agg(option_id order by day_id desc) filter (where agreed))[1] as shared_option,
           (array_agg(day_id order by day_id desc) filter (where agreed))[2] as also_day,
           max(day_id) filter (where not agreed) as differed_day
    from paired group by member_id
    having count(*) >= 3 and count(*) filter (where agreed) >= 2
  ), rotated as (
    select * from eligible order by md5(member_id::text || to_char(today, 'YYYYMMDD')), member_id limit 10
  )
  select coalesce(jsonb_agg(to_jsonb(rotated)), '[]'::jsonb) from rotated;
$$;

-- V1 voting records stay in storage. Return only neutral compatibility fields.
create or replace function gh_private.profile(member_id uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('id', m.id, 'name', m.name, 'avatar', m.avatar,
                            'created_at', m.created_at, 'points', 0)
    from gh_private.members m where m.id = member_id;
$$;

create function gh_private.board() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  base jsonb := gh_private.state(); -- Auth, binding, suspension, moderator and visible discussions.
  who uuid := (base #>> '{me,id}')::uuid;
  today date := (now() at time zone 'UTC')::date;
  own jsonb;
  others jsonb := '[]';
  matches jsonb := '[]';
  can_appear boolean;
  profiles jsonb;
  my_choices jsonb;
  queue jsonb := '[]';
begin
  if who is null then return base; end if;
  select discoverable into can_appear from gh_private.members where id = who;
  if can_appear then matches := gh_private.suggestions(who, today); end if;
  select jsonb_build_object('day_id', day_id, 'author_id', author_id,
      'option_id', option_id, 'note', case when hidden_at is null then note else '' end)
    into own from gh_private.answers where author_id = who and day_id = today;
  if own is not null then
    select coalesce(jsonb_agg(to_jsonb(answer)), '[]'::jsonb) into others from (
      select day_id, author_id, option_id, note from gh_private.live_answers
       where day_id = today and author_id <> who and gh_private.connected(who, author_id)
       order by created_at desc, author_id limit 50
    ) answer;
  end if;
  with ids as (
    select (m->>'id')::uuid as id from jsonb_array_elements(base->'members') m
    union select (a->>'author_id')::uuid from jsonb_array_elements(others) a
    union select (s->>'member_id')::uuid from jsonb_array_elements(matches) s
  )
  select jsonb_agg(gh_private.profile(id)) into profiles from ids;
  with available as (
    select (case when p->>'kind' = 'reply' then 'reply:' else 'post:' end) || (p->>'id') as target
      from jsonb_array_elements(base->'posts') p
    union all select 'scenario:' || (a->>'day_id') || ':' || (a->>'author_id')
      from jsonb_array_elements(others) a
  )
  select coalesce(jsonb_object_agg(i.target, i.kind), '{}'::jsonb) into my_choices
    from gh_private.live_impacts i join available using (target) where i.sender_id = who;

  -- A moderator may read the single reported answer, never the surrounding
  -- locked day's answers, the reporter ID or impact records.
  if (base->>'moderator')::boolean then
    select coalesce(jsonb_agg(to_jsonb(pending)), '[]'::jsonb) into queue from (
      select r.id, r.post_id, r.reason, coalesce(p.body, a.note) as body,
             a.day_id, a.option_id, m.name as author_name, r.created_at
        from gh_private.reports r
        left join gh_private.posts p on p.id = r.post_id
        left join gh_private.answers a on (a.day_id, a.author_id) = (r.answer_day, r.answer_author)
        join gh_private.members m on m.id = coalesce(p.author_id, a.author_id)
       where r.resolved_at is null and m.id <> who
       order by r.created_at, r.id limit 50
    ) pending;
  end if;
  return base || jsonb_build_object(
    'posts', (select coalesce(jsonb_agg(p || '{"helpful":0,"voted":false}'::jsonb), '[]'::jsonb)
                from jsonb_array_elements(base->'posts') p),
    'reports', queue, 'members', profiles,
    'day_id', today, 'mine', own, 'others', others,
    'discoverable', can_appear, 'suggestions', matches,
    'my_impacts', my_choices, 'impact_summary', gh_private.impact_summary(who)
  );
end;
$$;

create function public.gh_board() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.board();
$$;
create function public.gh_answer_scenario(p_day date, p_option text, p_note text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.answer_scenario(p_day, p_option, p_note);
$$;
create function public.gh_discovery(p_enabled boolean) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.discovery(p_enabled);
$$;
create function public.gh_set_impact(p_target text, p_kind text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.set_impact(p_target, p_kind);
$$;
create function public.gh_report_scenario(p_answer text, p_reason text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.report_scenario(p_answer, p_reason);
$$;

revoke all on all tables in schema gh_private from public, anon, authenticated;
revoke execute on all functions in schema gh_private from public, anon, authenticated;
grant execute on function gh_private.join_persona(date,int,text),
  gh_private.publish(text,text,text,uuid), gh_private.block_member(uuid,boolean),
  gh_private.report(uuid,text), gh_private.review(uuid,text),
  gh_private.board(), gh_private.answer_scenario(date,text,text),
  gh_private.discovery(boolean), gh_private.set_impact(text,text),
  gh_private.report_scenario(text,text) to authenticated;
revoke execute on function public.gh_state(), public.gh_vote(uuid),
  public.gh_board(), public.gh_answer_scenario(date,text,text), public.gh_discovery(boolean),
  public.gh_set_impact(text,text), public.gh_report_scenario(text,text) from public, anon, authenticated;
grant execute on function public.gh_board(), public.gh_answer_scenario(date,text,text),
  public.gh_discovery(boolean), public.gh_set_impact(text,text), public.gh_report_scenario(text,text)
  to authenticated;

-- Preserve the original installation UUID across the API upgrade.
do $upgrade$
declare marker jsonb := public.gh_instance() || '{"api":2}'::jsonb;
begin
  execute pg_catalog.format($ddl$
    create or replace function public.gh_instance() returns jsonb
      language sql immutable parallel safe security invoker set search_path = ''
      as $body$ select %L::pg_catalog.jsonb $body$
  $ddl$, marker);
  revoke execute on function public.gh_instance() from public, anon, authenticated;
  grant execute on function public.gh_instance() to anon, authenticated;
end
$upgrade$;
