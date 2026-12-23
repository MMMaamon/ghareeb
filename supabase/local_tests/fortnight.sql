-- Leave the v2 fixtures and the moderator claim unchanged for the pilot.
savepoint calendar_checks;
select public.must(public.gh_instance() = current_setting('t.marker')::jsonb || '{"api":3}'::jsonb,
                   'calendar upgrade preserves installation identity');
select public.must((select count(*) = 14 and count(distinct id) = 14 and
                   bool_and(array_length(choices,1) = 3 and comparable) from gh_private.scenarios),
                   'two weeks of comparable situations');
select public.must((select bool_and(slot = ((day_id - date '2026-12-17') % 7 + 7) % 7)
                    from gh_private.answers), 'existing answer slots stay weekly');
select public.must(gh_private.scenario_slot(date '2026-12-16') = 6 and
                   gh_private.scenario_slot(date '2026-12-17') = 0 and
                   gh_private.scenario_slot(date '2026-12-23') = 6 and
                   gh_private.fortnight_start() >= date '2026-12-24' and
                   gh_private.fortnight_start() > (select max(day_id) from gh_private.answers),
                   'cutover cannot reinterpret v2 answers');
do $fortnight$
declare
  start_day date := gh_private.fortnight_start();
  who uuid := current_setting('t.id13')::uuid;
  peer uuid := current_setting('t.id14')::uuid;
  day date;
  choice text;
  got int;
  n int;
begin
  start_day := start_day + ((14 - gh_private.scenario_slot(start_day)) % 14);
  update gh_private.members set discoverable = true where id in (who,peer);
  for n in 0..13 loop
    day := start_day + n;
    perform public.must(gh_private.scenario_slot(day) = n and gh_private.scenario_slot(day + 14) = n,
                        'calendar slot and repeat');
    select choices[1] into choice from gh_private.scenarios where slot = n;
    insert into gh_private.answers(day_id,author_id,option_id,slot) values (day,who,choice,99)
      returning slot into got;
    perform public.must(got = n,'slot is recomputed');
    insert into gh_private.answers(day_id,author_id,option_id) values (day,peer,choice);
  end loop;
  perform public.must(exists(select 1 from jsonb_array_elements(
      gh_private.suggestions(who,start_day + 13)) item
      where item->>'member_id' = peer::text and item->>'shared_option' = 'flowers'
        and (item->>'also_day')::date = start_day + 12), 'second-week matching');
  perform public.reject(format(
    'insert into gh_private.answers(day_id,author_id,option_id) values (%L,%L,''ask'')',
    start_day + 21,who),'gh_invalid');
  insert into gh_private.answers(day_id,author_id,option_id) values (start_day + 21,who,'other');
end
$fortnight$;
set local role anon;
select public.reject('select public.gh_board()', 'denied');
set local role authenticated;
select public.reject('select gh_private.board_v2()', 'denied');
select public.reject('select gh_private.scenario_slot(current_date)', 'denied');
select public.must(public.gh_board() ? 'fortnight_since','calendar boundary reaches client');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.gh_answer_scenario(current_setting('t.day')::date,current_setting('t.first'),'');
select public.reject(format('select public.gh_answer_scenario(%L,''invalid'','''')',
                     current_setting('t.day')),'gh_invalid');
rollback to calendar_checks;
release savepoint calendar_checks;
select 'GHAREEB_FORTNIGHT_PASS' as verification;
