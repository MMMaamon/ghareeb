-- Optional G1 contract for a disposable, authenticated local pilot only.
-- Install in one transaction after closed_test.sql. No changes to the board.
do $guard$
begin
  if pg_catalog.to_regprocedure('gh_private.require_pilot()') is null
     or pg_catalog.to_regprocedure('public.gh_instance()') is null
     or pg_catalog.to_regprocedure('gh_private.pilot_self()') is null then
    raise exception 'gh_pilot_required';
  end if;
  if current_setting('ghareeb.disposable_cluster',true) is distinct from 'yes'
     or (public.gh_instance() @> '{"app":"ghareeb","api":3}'::jsonb) is not true then
    raise exception 'gh_disposable_required';
  end if;
end
$guard$;

create table gh_private.challenge_switch (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default false
);
insert into gh_private.challenge_switch default values;

-- No copied answer, private note, clear bearer token, guest identity or guess.
create table gh_private.challenges (
  digest bytea primary key,
  author_id uuid not null,
  day_id date not null,
  created_at timestamptz not null default clock_timestamp(),
  ended boolean not null default false,
  foreign key(day_id,author_id) references gh_private.answers on delete cascade
);
create index challenges_by_author on gh_private.challenges(author_id, created_at desc);
alter table gh_private.challenges enable row level security;
alter table gh_private.challenge_switch enable row level security;
revoke all on gh_private.challenge_switch, gh_private.challenges from public, anon, authenticated;

-- Invalidated grants cannot revive after an appeal or reveal a changed answer.
create function gh_private.invalidate_challenge() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'members' then
    update gh_private.challenges set ended = true where author_id = old.id and not ended;
  else
    update gh_private.challenges set ended = true
     where author_id = old.author_id and day_id = old.day_id and not ended;
  end if;
  return null;
end;
$$;
create trigger invalidate_on_suspension after update of suspended_at on gh_private.members
  for each row when (new.suspended_at is not null)
  execute function gh_private.invalidate_challenge();
create trigger invalidate_on_answer_change after update of hidden_at,option_id,slot on gh_private.answers
  for each row when (new.hidden_at is not null or old.option_id <> new.option_id or old.slot <> new.slot)
  execute function gh_private.invalidate_challenge();

create function gh_private.require_challenges() returns void
language plpgsql set search_path = '' as $$
begin
  perform gh_private.require_pilot();
  perform 1 from gh_private.challenge_switch where enabled for share;
  if not found then raise exception 'gh_challenge_off'; end if;
end;
$$;

create function gh_private.create_challenge(p_day date,p_option text,p_consent boolean)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  who uuid;
  token uuid := gen_random_uuid();
begin
  perform gh_private.require_challenges();
  who := gh_private.actor();
  if p_consent is not true then raise exception 'gh_consent'; end if;
  perform 1 from gh_private.answers a join gh_private.scenarios s on s.slot=a.slot
   where a.author_id=who and a.day_id=p_day and a.hidden_at is null
     and a.day_id <= (clock_timestamp() at time zone 'UTC')::date
     and s.comparable and a.option_id=p_option and a.option_id=any(s.choices)
   for share of a;
  if not found then raise exception 'gh_missing'; end if;
  delete from gh_private.challenges where author_id=who
    and created_at <= clock_timestamp() - interval '24 hours';
  if (select count(*) from gh_private.challenges where author_id=who) >= 3 then
    raise exception 'gh_limit';
  end if;
  insert into gh_private.challenges(digest,author_id,day_id)
    values (sha256(uuid_send(token)),who,p_day);
  return token;
end;
$$;

-- A null internal guess means a neutral preview. A reveal atomically consumes
-- the card, even for a wrong guess. Use wall time again after acquiring locks.
create function gh_private.challenge(p_token uuid,p_guess text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.pilot_self();
  key_hash bytea := sha256(uuid_send(p_token));
  owner_id uuid;
  answer_day date;
  prompt record;
  guest_ready boolean;
  issued timestamptz;
begin
  perform gh_private.require_challenges();
  select author_id,day_id into owner_id,answer_day from gh_private.challenges
   where digest=key_hash and not ended;
  if not found or who=owner_id then raise exception 'gh_missing'; end if;
  -- Blocking and suspension take a write lock on a member. Always take both
  -- in the same order, then recheck access against the current committed state.
  perform 1 from gh_private.members where id in (who,owner_id) order by id for share;
  perform gh_private.pilot_self();
  if not gh_private.connected(who,owner_id) then raise exception 'gh_missing'; end if;
  select a.option_id,s.id,s.choices into prompt from gh_private.answers a
    join gh_private.scenarios s on s.slot=a.slot and s.comparable and a.option_id=any(s.choices)
    join gh_private.members m on m.id=a.author_id
   where a.author_id=owner_id and m.suspended_at is null
     and a.day_id=answer_day and a.hidden_at is null for share of a;
  if not found then raise exception 'gh_missing'; end if;
  -- A guess never substitutes for the guest's own daily participation.
  if p_guess is not null then
    perform 1 from gh_private.answers where day_id=answer_day and author_id=who
      and hidden_at is null for share;
    guest_ready := found;
  end if;
  select created_at into issued from gh_private.challenges
    where digest=key_hash and not ended for update;
  if not found or issued <= clock_timestamp() - interval '24 hours' then
    raise exception 'gh_missing';
  end if;
  if p_guess is null then return jsonb_build_object('scenario_id',prompt.id); end if;
  if guest_ready is not true then raise exception 'gh_locked'; end if;
  if (p_guess = any(prompt.choices)) is not true then raise exception 'gh_invalid'; end if;
  update gh_private.challenges set ended=true where digest=key_hash;
  return jsonb_build_object('option_id',prompt.option_id);
end;
$$;

-- Consent can be withdrawn during a pause. Unknown and foreign tokens are
-- indistinguishable and yield no receipt containing the recipient's activity.
create function gh_private.revoke_challenge(p_token uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare who uuid := gh_private.actor();
begin
  update gh_private.challenges set ended=true
    where digest=sha256(uuid_send(p_token)) and author_id=who;
end;
$$;

create function public.gh_create_challenge(p_day date,p_option text,p_consent boolean)
returns uuid language sql security invoker set search_path = '' as $$
  select gh_private.create_challenge(p_day,p_option,p_consent);
$$;
create function public.gh_preview_challenge(p_token uuid) returns jsonb
language sql security invoker set search_path = '' as $$
  select gh_private.challenge(p_token,null);
$$;
create function public.gh_guess_challenge(p_token uuid,p_guess text) returns jsonb
language sql security invoker set search_path = '' as $$
  select gh_private.challenge(p_token,coalesce(p_guess,''));
$$;
create function public.gh_revoke_challenge(p_token uuid) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.revoke_challenge(p_token);
$$;
revoke execute on function gh_private.require_challenges(), gh_private.invalidate_challenge(),
  gh_private.create_challenge(date,text,boolean), gh_private.challenge(uuid,text),
  gh_private.revoke_challenge(uuid), public.gh_create_challenge(date,text,boolean),
  public.gh_preview_challenge(uuid), public.gh_guess_challenge(uuid,text),
  public.gh_revoke_challenge(uuid) from public, anon, authenticated;
grant execute on function gh_private.create_challenge(date,text,boolean), gh_private.challenge(uuid,text),
  gh_private.revoke_challenge(uuid), public.gh_create_challenge(date,text,boolean),
  public.gh_preview_challenge(uuid), public.gh_guess_challenge(uuid,text),
  public.gh_revoke_challenge(uuid) to authenticated;
