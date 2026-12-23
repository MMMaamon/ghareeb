-- Upgrade the populated v1 board. Its three original accounts include a
-- suspended member, a member with changed phone and a moderator, respectively.
select public.must(public.gh_instance() = current_setting('t.marker')::jsonb || '{"api":2}'::jsonb,
                   'only API version changes');
set local role anon;
select public.must(public.gh_instance()->>'api' = '2', 'v2 public marker');
select public.reject('select public.gh_board()', 'denied');
select public.must(not exists (
  select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname ~ '^gh_' and p.proname <> 'gh_instance'
      and has_function_privilege(current_user, p.oid, 'execute')
), 'anonymous users cannot reach any community RPC');
set local role authenticated;
select public.reject('select public.gh_state()', 'denied');
select public.reject('select public.gh_vote(gen_random_uuid())', 'denied');
select public.reject('select gh_private.state()', 'denied');
select public.reject('select * from gh_private.answers', 'denied');
select public.reject('select * from gh_private.impacts', 'denied');
select public.reject('select * from gh_private.live_impacts', 'denied');
select public.reject('select gh_private.impact_summary(gen_random_uuid())', 'denied');
select public.reject('select gh_private.suggestions(gen_random_uuid(),current_date)', 'denied');
select public.reject('select public.gh_board()', 'gh_phone');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.reject('select public.gh_board()', 'gh_suspended');
select public.reject('select public.gh_discovery(true)', 'gh_suspended');
reset role;

-- Four fictional accounts. Use fixed claims (never users from the host).
insert into auth.users (id, phone, phone_confirmed_at)
  select ('00000000-0000-0000-0000-0000000000' || n::text)::uuid, '120255501' || n::text, now()
  from generate_series(11, 14) n;
select set_config('t.day', to_char(now() at time zone 'UTC','YYYY-MM-DD'), true);
select set_config('t.first', choices[1], true), set_config('t.second', choices[2], true)
  from gh_private.scenarios where slot = ((current_setting('t.day')::date - date '2026-12-17') % 7 + 7) % 7;

set local role authenticated;
do $new$
declare n integer;
begin
  for n in 11..14 loop
    perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || n::text, true);
    perform public.must(public.gh_board()->'me' = 'null'::jsonb, 'no board before joining');
    perform public.reject('select public.gh_discovery(true)', 'gh_forbidden');
    perform public.gh_join('1995-08-08',2,'قط هادئ');
    perform set_config('t.id' || n::text, public.gh_board()#>>'{me,id}', true);
  end loop;
end
$new$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
do $owner$
declare
  today date := current_setting('t.day')::date;
  choice text := current_setting('t.first');
  s jsonb := public.gh_board();
  answer text := current_setting('t.day') || ':' || current_setting('t.id11');
begin
  perform public.must(s->>'day_id' = current_setting('t.day') and s->>'discoverable' = 'false'
    and s->'suggestions' = '[]' and s->'others' = '[]', 'private by default');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today - 1,choice,''), 'gh_day');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today,'invalid',''), 'gh_invalid');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today,choice,'www.example.com'), 'gh_contact');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today,choice,'يا كلب'), 'gh_abuse');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today,choice,repeat('a',281)), 'gh_invalid');
  perform public.gh_answer_scenario(today, choice, 'ملاحظة خاصة بالموقف الأول');
  perform public.gh_answer_scenario(today, choice, 'ملاحظة خاصة بالموقف الأول');
  perform public.reject(format('select public.gh_answer_scenario(%L,%L,%L)',today,'other',''), 'gh_answered');
  perform public.must(public.gh_board()#>>'{mine,option_id}' = choice, 'one immutable answer');
  perform public.reject(format('select public.gh_set_impact(%L,''support'')', 'scenario:' || answer), 'gh_forbidden');
  perform public.reject(format('select public.gh_report_scenario(%L,''بلاغ'')', answer), 'gh_forbidden');
  perform public.gh_publish('life','story','أول حكاية جديدة',null);
  perform set_config('t.story', public.gh_board()#>>'{posts,0,id}', true);
  perform public.gh_publish('life','reply','تجربة الرد',current_setting('t.story')::uuid);
  perform set_config('t.reply', public.gh_board()#>>'{posts,1,id}', true);
  perform public.gh_discovery(true);
end
$owner$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
do $peer$
declare
  today date := current_setting('t.day')::date;
  answer text := current_setting('t.day') || ':' || current_setting('t.id11');
  target text := 'scenario:' || answer;
  story text := 'post:' || current_setting('t.story');
  reply text := 'reply:' || current_setting('t.reply');
  s jsonb := public.gh_board();
begin
  perform public.must(s->'others' = '[]' and s::text not like '%ملاحظة خاصة%', 'answers locked on server');
  perform public.reject(format('select public.gh_set_impact(%L,''support'')',target), 'gh_missing');
  perform public.reject(format('select public.gh_report_scenario(%L,''بلاغ'')',answer), 'gh_missing');
  perform public.gh_answer_scenario(today,current_setting('t.first'),'شاهد من اليوم');
  s := public.gh_board();
  perform public.must(s#>>'{others,0,note}' = 'ملاحظة خاصة بالموقف الأول' and
      s#>>'{others,0,author_id}' = current_setting('t.id11'), 'answered participant sees peer');
  perform public.gh_set_impact(target,'support');
  perform public.gh_set_impact(target,'relief');
  perform public.gh_set_impact(target,'relief');
  perform public.must(public.gh_board()->'my_impacts' = jsonb_build_object(target,'relief'), 'set replaces, retry safe');
  perform public.gh_set_impact(target,null);
  perform public.must(public.gh_board()->'my_impacts' = '{}','cancel impact');
  perform public.reject(format('select public.gh_set_impact(%L,''unknown'')',story), 'gh_invalid');
  perform public.reject(format('select public.gh_set_impact(%L,''support'')',
                               'reply:' || current_setting('t.story')), 'gh_missing');
  perform public.gh_set_impact(story,'support');
  perform public.gh_set_impact(reply,'support');
  perform public.gh_set_impact(target,'support');
  perform public.gh_report_scenario(answer,'تحقق من الخصوصية');
  perform public.reject(format('select public.gh_report_scenario(%L,''بلاغ'')',answer), 'gh_duplicate');
  perform public.must(public.gh_board()->'reports' = '[]', 'reporter cannot view reports');
  perform public.gh_discovery(true);
end
$peer$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(public.gh_board()->'impact_summary' = '[]', 'one sender three times insufficient');
select public.must(public.gh_board()->'my_impacts' = '{}', 'author cannot see sender actions');
select public.must(public.gh_board()->'reports' = '[]', 'author cannot view report');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.gh_set_impact('post:' || current_setting('t.story'), 'support');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.gh_set_impact('post:' || current_setting('t.story'), 'support');
select public.must(public.gh_board()->'impact_summary' = '[]', 'no other member summary');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(public.gh_board()->'impact_summary' = '["support"]', 'three senders qualify without counts');

-- Test calendar edges with fixture-only inserts. Shared opinions are independent
-- of the last 50 posts and hidden while either party has not opted in.
reset role;
insert into gh_private.answers(day_id, author_id, option_id, note)
  select d.day_id, m.id, sc.choices[case when n = 2 and m.id = current_setting('t.id12')::uuid then 2 else 1 end],
        'نص سابق غير معروض'
    from generate_series(1, 2) n
    cross join lateral (select current_setting('t.day')::date - n as day_id) d
    join gh_private.scenarios sc on sc.slot = ((d.day_id - date '2026-12-17') % 7 + 7) % 7
    cross join gh_private.members m
   where m.id in (current_setting('t.id11')::uuid,current_setting('t.id12')::uuid);
set local role authenticated;
do $matches$
declare s jsonb := public.gh_board();
begin
  perform public.must(s#>>'{suggestions,0,member_id}' = current_setting('t.id12')
      and s#>>'{suggestions,0,shared_option}' = current_setting('t.first')
      and s#>>'{suggestions,0,agreed_day}' = current_setting('t.day')
      and (s#>>'{suggestions,0,differed_day}')::date = current_setting('t.day')::date - 2
      and s::text not like '%نص سابق%', 'two agreed, three comparable, no note');
  perform public.gh_discovery(false);
  perform public.must(public.gh_board()->'suggestions' = '[]', 'opt-out removes suggestions');
end
$matches$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_board()->'suggestions' = '[]', 'opt-out both directions');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.gh_discovery(true);
select public.gh_block(current_setting('t.id12')::uuid,true);
select public.must(public.gh_board()->'impact_summary' = '[]', 'blocked sender excluded');
select public.must(public.gh_board()->'suggestions' = '[]', 'block removes suggestions');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
do $blocked$
declare
  s jsonb := public.gh_board();
  answer text := current_setting('t.day') || ':' || current_setting('t.id11');
begin
  perform public.must(s->'others' = '[]' and s->'suggestions' = '[]' and s->'my_impacts' = '{}'
      and s->'posts' = '[]', 'reciprocal block covers scenarios and discussions');
  perform public.reject(format('select public.gh_set_impact(%L,''relief'')','scenario:'||answer), 'gh_missing');
  perform public.reject(format('select public.gh_report_scenario(%L,''بلاغ'')',answer), 'gh_missing');
end
$blocked$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.gh_block(current_setting('t.id12')::uuid,false);
reset role;
savepoint boundaries;
-- Repeating the same two prompts in another week does not supply a third one.
insert into gh_private.answers(day_id, author_id, option_id)
  select day_id - 7, author_id, option_id from gh_private.answers
    where day_id >= current_setting('t.day')::date - 1;
update gh_private.scenarios set comparable = false where slot =
  ((current_setting('t.day')::date - 2 - date '2026-12-17') % 7 + 7) % 7;
set local role authenticated;
select public.must(public.gh_board()->'suggestions' = '[]', 'sensitive and repeated prompts ignored');
rollback to boundaries;
-- No post-feed participation is necessary, and the projected profile must
-- remain available even if the suggested member no longer wrote a visible post.
insert into gh_private.posts(author_id, topic, kind, body, created_at)
  select current_setting('t.id13')::uuid,'life','story','حكاية رقم ' || n, now() + n * interval '1 second'
    from generate_series(1, 51) n;
set local role authenticated;
select public.must(jsonb_array_length(public.gh_board()->'posts') = 50
    and public.gh_board()#>>'{suggestions,0,member_id}' = current_setting('t.id12')
    and exists (select 1 from jsonb_array_elements(public.gh_board()->'members') m
                 where m->>'id' = current_setting('t.id12')), 'match independent of feed bounds');
rollback to boundaries;
update gh_private.impacts set created_at = now() - interval '720 hours'
  where sender_id = current_setting('t.id14')::uuid;
set local role authenticated;
select public.must(public.gh_board()->'impact_summary' = '["support"]', 'exact thirty-day boundary');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.gh_set_impact('post:' || current_setting('t.story'), 'support');
reset role;
select public.must((select created_at = now() - interval '720 hours' from gh_private.impacts where
  sender_id = current_setting('t.id14')::uuid), 'retrying impact preserves timestamp');
rollback to boundaries;
update gh_private.answers set option_id = 'other' where day_id = current_setting('t.day')::date - 2;
update gh_private.impacts set created_at = now() - interval '721 hours'
  where sender_id = current_setting('t.id14')::uuid;
set local role authenticated;
select public.must(public.gh_board()->'suggestions' = '[]', 'other cannot be third qualifying day');
select public.must(public.gh_board()->'impact_summary' = '[]', 'expired sender excluded');
rollback to boundaries;
update gh_private.members set suspended_at = now() where id = current_setting('t.id12')::uuid;
set local role authenticated;
select public.must(public.gh_board()->'suggestions' = '[]' and public.gh_board()->'impact_summary' = '[]',
                   'suspension removes match and impacts');
rollback to boundaries;
update gh_private.answers set day_id = day_id - 28 where day_id = current_setting('t.day')::date - 2;
set local role authenticated;
select public.must(public.gh_board()->'suggestions' = '[]', 'thirty days ago not included');
rollback to boundaries;
release savepoint boundaries;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
do $moderation$
declare
  s jsonb := public.gh_board();
  item uuid := (s#>>'{reports,0,id}')::uuid;
begin
  perform public.must(s->'others' = '[]' and s#>>'{reports,0,body}' = 'ملاحظة خاصة بالموقف الأول'
     and s#>>'{reports,0,option_id}' = current_setting('t.first') and s#>>'{reports,0,day_id}' = current_setting('t.day')
     and s::text !~ '(reporter|sender_id|شاهد من اليوم|account_id|phone)', 'moderator receives only reported answer');
  perform public.gh_review(item,'hide');
  perform public.reject(format('select public.gh_review(%L,''dismiss'')',item), 'gh_missing');
end
$moderation$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_board()->'others' = '[]' and public.gh_board()->'suggestions' = '[]',
                   'hidden answer removed from all matches');
select public.gh_report(current_setting('t.story')::uuid, 'بلاغ حكاية');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.gh_review((public.gh_board()#>>'{reports,0,id}')::uuid,'hide');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(public.gh_board()->'impact_summary' = '[]', 'hidden post and descendants excluded');
reset role;
select public.must((select count(*) = 5 from gh_private.decisions), 'both decisions audited');
select 'GHAREEB_PARTICIPATION_PASS' as verification;
