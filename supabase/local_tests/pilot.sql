select public.must(public.gh_instance()->>'api' = '3','pilot leaves API 3 marker unchanged');
set local role anon;
select public.reject('select public.gh_inbox()', 'denied');
set local role authenticated;
select public.reject('select * from gh_private.messages','denied');
select public.reject('select * from gh_private.invitations','denied');
select public.reject('update gh_private.pilot_switch set enabled=true','denied');
select public.reject('select gh_private.review(gen_random_uuid(),''hide'')','denied');
select public.must(public.gh_board()->>'pilot' = 'false' and public.gh_inbox()->>'enabled' = 'false',
                   'default off');
select public.reject('select public.gh_invite(gen_random_uuid())','gh_chat_off');
reset role;
update gh_private.pilot_switch set enabled = true;
set local role authenticated;
select public.reject(format('select public.gh_invite(%L)',current_setting('t.id13')), 'gh_forbidden');
reset role;
select set_config('t.mod',(select member_id::text from gh_private.moderators limit 1),true);
-- All five test accounts now share three mutually comparable days.
insert into gh_private.answers(day_id,author_id,option_id)
  select d.day_id,m.id,sc.choices[1]
  from generate_series(3,5) n
  cross join lateral (select current_setting('t.day')::date - n as day_id) d
  join gh_private.scenarios sc on sc.slot = gh_private.scenario_slot(d.day_id)
  cross join gh_private.members m
  where m.id in (current_setting('t.id11')::uuid,current_setting('t.id12')::uuid,
                 current_setting('t.id13')::uuid,current_setting('t.id14')::uuid,current_setting('t.mod')::uuid);
set local role authenticated;
select public.reject(format('select public.gh_invite(%L)',current_setting('t.id13')), 'gh_forbidden');
reset role;
update gh_private.members set discoverable = true where id in
  (current_setting('t.id13')::uuid,current_setting('t.id14')::uuid,current_setting('t.mod')::uuid);
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.gh_invite(current_setting('t.id12')::uuid);
select set_config('t.chat',public.gh_inbox()#>>'{invitations,0,id}',true);
do $pending$
declare
  chat uuid := current_setting('t.chat')::uuid;
  inbox jsonb := public.gh_inbox();
begin
  perform public.must(inbox#>>'{invitations,0,status}' = 'pending'
    and inbox#>>'{invitations,0,outgoing}' = 'true' and inbox#>>'{invitations,0,peer,id}' = current_setting('t.id12')
    and inbox::text !~ '(phone|account_id|body|reason|note)','invitation includes no text or identities');
  perform public.reject(format('select public.gh_respond(%L,''accept'')',chat),'gh_forbidden');
  perform public.reject(format('select public.gh_thread(%L)',chat),'gh_missing');
  perform public.reject(format('select public.gh_send(%L,''قبل الموافقة'')',chat),'gh_missing');
  perform public.reject(format('select public.gh_invite(%L)',current_setting('t.id12')), 'gh_duplicate');
end
$pending$;
savepoint pending;
select public.gh_invite(current_setting('t.id13')::uuid);
select public.gh_invite(current_setting('t.id14')::uuid);
select public.reject(format('select public.gh_invite(%L)',current_setting('t.mod')), 'gh_limit');
rollback to pending;
select public.gh_respond(current_setting('t.chat')::uuid,'cancel');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.reject(format('select public.gh_respond(%L,''accept'')',current_setting('t.chat')),'gh_forbidden');
rollback to pending;
select public.gh_discovery(false);
select public.gh_discovery(true);
select public.must(public.gh_inbox()->'invitations' = '[]', 'opt-out permanently cancels pending');
rollback to pending;
select public.gh_block(current_setting('t.id12')::uuid,true);
select public.gh_block(current_setting('t.id12')::uuid,false);
select public.must(public.gh_inbox()->'invitations' = '[]', 'unblock cannot restore pending invitation');
rollback to pending;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.gh_respond(current_setting('t.chat')::uuid,'decline');
select public.reject(format('select public.gh_invite(%L)',current_setting('t.id11')), 'gh_duplicate');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.reject(format('select public.gh_invite(%L)',current_setting('t.id12')), 'gh_duplicate');
select public.must(public.gh_inbox()->'unavailable' ? current_setting('t.id12'), 'declined peer unavailable');
rollback to pending;
release savepoint pending;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_inbox()#>>'{invitations,0,outgoing}' = 'false', 'recipient only');
select public.gh_respond(current_setting('t.chat')::uuid,'accept');
select public.gh_respond(current_setting('t.chat')::uuid,'accept');
select public.must(jsonb_array_length(public.gh_inbox()->'invitations') = 1
    and public.gh_inbox()#>>'{invitations,0,status}' = 'accepted', 'acceptance is idempotent');
select public.gh_discovery(false);
select public.must(public.gh_thread(current_setting('t.chat')::uuid) = '[]','acceptance independent of discovery');
select public.gh_send(current_setting('t.chat')::uuid,'حديث عادي لا يظهر للمشرف');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
do $sender$
declare chat uuid := current_setting('t.chat')::uuid;
begin
  perform public.reject(format('select public.gh_send(%L,''test@example.com'')',chat),'gh_contact');
  perform public.reject(format('select public.gh_send(%L,''يا كلب'')',chat),'gh_abuse');
  perform public.reject(format('select public.gh_send(%L,repeat(''a'',1201))',chat),'gh_invalid');
  perform public.gh_send(chat,'رسالة محددة للمراجعة');
  perform public.must(public.gh_thread(chat)#>>'{0,mine}'='false' and public.gh_thread(chat)#>>'{1,mine}'='true',
                      'messages are ordered and private');
  perform set_config('t.message',public.gh_thread(chat)#>>'{1,id}',true);
  perform public.reject(format('select public.gh_report_message(%L,''ذاتي'')',current_setting('t.message')),'gh_missing');
end
$sender$;
savepoint accepted;
select public.gh_respond(current_setting('t.chat')::uuid,'close');
select public.reject(format('select public.gh_send(%L,''بعد الإغلاق'')',current_setting('t.chat')),'gh_missing');
rollback to accepted;
do $quota$
declare chat uuid := current_setting('t.chat')::uuid;
begin
  for n in 2..30 loop perform public.gh_send(chat,'رسالة ' || n); end loop;
  perform public.reject(format('select public.gh_send(%L,''رسالة زائدة'')',chat),'gh_limit');
end
$quota$;
rollback to accepted;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat')),'gh_missing');
select public.reject(format('select public.gh_send(%L,''غريب'')',current_setting('t.chat')),'gh_missing');
select public.reject(format('select public.gh_report_message(%L,''غريب'')',current_setting('t.message')),'gh_missing');
rollback to accepted;
release savepoint accepted;
reset role;
update gh_private.pilot_switch set enabled = false;
set local role authenticated;
select public.must(public.gh_board()->>'pilot' = 'false' and public.gh_inbox()->'invitations' = '[]',
                   'emergency pause leaves board available');
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat')),'gh_chat_off');
select public.reject(format('select public.gh_send(%L,''توقف'')',current_setting('t.chat')),'gh_chat_off');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.gh_report_message(current_setting('t.message')::uuid,'بلاغ عن رسالة واحدة');
select public.reject(format('select public.gh_report_message(%L,''تكرار'')',current_setting('t.message')),'gh_duplicate');
select public.must(public.gh_board()->'reports' = '[]','ordinary members cannot see reports');
reset role;
update gh_private.pilot_switch set enabled = true;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat')),'gh_missing');
select public.must(public.gh_board()#>>'{reports,0,body}' like '%رسالة محددة للمراجعة%'
  and (public.gh_board()->'reports')::text !~ '(حديث عادي|sender_id|message_id|reporter|invitation_id|phone)',
  'moderator receives only the specified message');
savepoint decision;
select public.gh_review((public.gh_board()#>>'{reports,0,id}')::uuid,'suspend');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_inbox()->'invitations' = '[]','suspension closes thread');
rollback to decision;
release savepoint decision;
select public.gh_review((public.gh_board()#>>'{reports,0,id}')::uuid,'hide');
select public.must(public.gh_board()->'reports' = '[]','message report resolved');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(jsonb_array_length(public.gh_thread(current_setting('t.chat')::uuid)) = 1,'only hidden message removed');
select public.gh_block(current_setting('t.id11')::uuid,true);
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.reject(format('select public.gh_send(%L,''مسودة قبل الحظر'')',current_setting('t.chat')),'gh_missing');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.gh_block(current_setting('t.id11')::uuid,false);
select public.gh_discovery(true);
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat')),'gh_missing');
select public.reject(format('select public.gh_invite(%L)',current_setting('t.id11')), 'gh_duplicate');
reset role;
select public.must((select count(*) = 6 from gh_private.decisions),'specific message decision audited');
-- The run.sh harness creates and discards its own cluster. Guard against
-- mistakenly running this fixture in an existing Auth environment.
savepoint deletion_check;
do $delete_fixture$
declare
  person uuid := current_setting('t.id11')::uuid;
  peer uuid := current_setting('t.id12')::uuid;
  chat uuid := current_setting('t.chat')::uuid;
  decisions_before jsonb;
begin
  if current_setting('ghareeb.disposable_cluster',true) is distinct from 'yes'
     or pg_catalog.to_regprocedure('public.must(boolean,text)') is null
     or (select count(*) from auth.users) <> 9 then
    raise exception 'disposable test cluster required';
  end if;
  select jsonb_agg(to_jsonb(d) order by report_id) into decisions_before from gh_private.decisions d;
  perform public.must((select count(*) = 2 from gh_private.messages where invitation_id = chat),
                      'fixture has messages from both sides');
  perform public.must(exists(select 1 from gh_private.reports where message_id = current_setting('t.message')::uuid),
                      'fixture has a message report');
  delete from auth.users where id = '00000000-0000-0000-0000-000000000011';
  perform public.must(not exists (select 1 from gh_private.members where id = person)
       and not exists (select 1 from gh_private.posts where author_id = person)
       and not exists (select 1 from gh_private.answers where author_id = person)
       and not exists (select 1 from gh_private.impacts where sender_id = person or answer_author = person
         or post_id in (current_setting('t.story')::uuid,current_setting('t.reply')::uuid))
       and not exists (select 1 from gh_private.invitations where person in (initiator,recipient))
       and not exists (select 1 from gh_private.messages where invitation_id = chat)
       and not exists (select 1 from gh_private.reports where reporter_id = person or answer_author = person
          or message_id = current_setting('t.message')::uuid or post_id = current_setting('t.story')::uuid)
       and exists (select 1 from gh_private.members where id = peer)
       and exists (select 1 from gh_private.answers where author_id = peer),
       'deletion cascade removes thread contents and reports while keeping unrelated peer data');
  perform public.must(decisions_before = (select jsonb_agg(to_jsonb(d) order by report_id)
                      from gh_private.decisions d), 'only decision metadata retained separately');
end
$delete_fixture$;
rollback to deletion_check;
release savepoint deletion_check;
select public.must(exists(select 1 from gh_private.members where id = current_setting('t.id11')::uuid),
    'deletion probe rolled back');
select 'GHAREEB_DELETION_ROLLBACK_PASS' as verification;
select 'GHAREEB_PILOT_PASS' as verification;
