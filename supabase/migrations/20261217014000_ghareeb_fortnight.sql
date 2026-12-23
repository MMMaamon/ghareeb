-- API 3. Run atomically on a Ghareeb v2 database before the optional pilot.
-- No answer, report, impact or installation identifier is rewritten.
do $guard$
begin
  if pg_catalog.to_regprocedure('public.gh_instance()') is null or
     pg_catalog.to_regprocedure('gh_private.board()') is null or
     pg_catalog.to_regclass('gh_private.answers') is null then
    raise exception 'gh_instance_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":2}'::jsonb) is not true or
     (public.gh_instance()->>'instance_id')::uuid is null then
    raise exception 'gh_instance_required';
  end if;
end
$guard$;

alter table gh_private.scenarios drop constraint scenarios_slot_check,
  add constraint scenarios_slot_check check (slot between 0 and 13);
insert into gh_private.scenarios(slot, id, choices, comparable) values
  (7,  'listening', '{listen,clarify,return}', true),
  (8,  'rain',      '{shelter,museum,postpone}', true),
  (9,  'recipe',    '{taste,portion,remake}', true),
  (10, 'ride',      '{quiet,playlist,story}', true),
  (11, 'puzzle',    '{hint,demo,wait}', true),
  (12, 'surprise',  '{visit,voice,album}', true),
  (13, 'garden',    '{flowers,herbs,shade}', true);

-- Keep the exact stored slots. On an installation that already has later
-- weekly answers, switch after the last such day. This also protects a day
-- containing only "other" answers, where the prompt is otherwise ambiguous.
alter table gh_private.answers alter column slot drop expression,
  alter column slot set not null;
do $calendar$
declare
  first_day date := greatest(date '2026-12-24',
                             (select max(day_id) + 1 from gh_private.answers));
begin
  execute pg_catalog.format($ddl$
    create function gh_private.fortnight_start() returns date
      language sql immutable parallel safe set search_path = ''
      as $body$ select date %L $body$
  $ddl$, to_char(first_day,'YYYY-MM-DD'));
end
$calendar$;

create function gh_private.scenario_slot(p_day date) returns int
language sql immutable strict set search_path = '' as $$
  select case when p_day < gh_private.fortnight_start()
              then ((p_day - date '2026-12-17') % 7 + 7) % 7
              else (p_day - date '2026-12-17') % 14 end;
$$;

-- Reject a mismatched option even from maintenance SQL. Recompute the
-- slot on writes without changing the layout of the live_answers view.
create function gh_private.assign_scenario_slot() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.slot := gh_private.scenario_slot(new.day_id);
  if not exists (select 1 from gh_private.scenarios s
                  where s.slot = new.slot and
                    (new.option_id = 'other' or new.option_id = any(s.choices))) then
    raise exception 'gh_invalid';
  end if;
  return new;
end;
$$;
create trigger assign_scenario_slot before insert or update of slot, day_id, option_id
  on gh_private.answers for each row execute function gh_private.assign_scenario_slot();

create or replace function gh_private.answer_scenario(p_day date, p_option text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  clean text;
begin
  if p_day is distinct from (now() at time zone 'UTC')::date then
    raise exception 'gh_day';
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

-- Keep authorisation and answer visibility in the existing board RPC. The
-- calendar cutoff is needed to localise historical reports and suggestions.
alter function gh_private.board() rename to board_v2;
create function gh_private.board() returns jsonb
language sql stable security definer set search_path = '' as $$
  select gh_private.board_v2() ||
         pg_catalog.jsonb_build_object('fortnight_since', gh_private.fortnight_start());
$$;
create or replace function public.gh_board() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.board();
$$;
revoke execute on function gh_private.board_v2(), gh_private.board(),
  gh_private.scenario_slot(date), gh_private.fortnight_start(),
  gh_private.assign_scenario_slot() from public, anon, authenticated;
grant execute on function gh_private.board() to authenticated;

do $upgrade$
declare marker jsonb := public.gh_instance() || '{"api":3}'::jsonb;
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
