-- The appeals fixture leaves an accepted chat, one pending report, messaging
-- paused and several fictional moderators. Nothing in this rehearsal persists.
savepoint safety_drill;
select public.must(current_setting('ghareeb.disposable_cluster',true)='yes','disposable safety fixture');
update gh_private.pilot_switch set enabled=true where singleton;
set local role anon;
select public.reject('select gh_private.safety_stop()', 'denied');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.reject('select gh_private.safety_stop(''age'')', 'denied');
select public.reject('select * from gh_private.safety_status', 'denied');
select public.reject('select gh_private.safety_resume(null,true,true,true)', 'denied');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.gh_publish('life','story','نقاش تجريبي مستمر',null);
select public.gh_invite(current_setting('t.id14')::uuid);
select set_config('t.pend', public.gh_inbox()#>>'{invitations,0,id}',true);
select public.must(public.gh_board()->>'pilot'='true','active before emergency');
reset role;
select set_config('t.stop1',gh_private.safety_stop('age')::text,true);
select public.must((select not enabled and safety_category='age' and safety_since is not null
  and safety_id::text=current_setting('t.stop1') and reports_waiting>0
  and to_jsonb(s)-array['enabled','safety_id','safety_category','safety_since',
      'reports_waiting','appeals_waiting','active_reviewers']='{}'
  from gh_private.safety_status s),'stop is active, operator only sees minimal status');
do $guard$
begin
  begin
    update gh_private.pilot_switch set enabled=true where singleton;
    raise exception 'unguarded restart';
  exception when check_violation then null;
  end;
end
$guard$;
select public.reject(format('select gh_private.safety_resume(%L,true,true,true)',current_setting('t.stop1')),
  'gh_review_pending');
select set_config('t.stop2',gh_private.safety_stop('abuse')::text,true);
select public.reject(format('select gh_private.safety_resume(%L,true,true,true)',current_setting('t.stop1')),
  'gh_stale');
select public.must((select safety_category='abuse' from gh_private.safety_status),'second reason');
select set_config('t.stop3',gh_private.safety_stop('private text never copied')::text,true);
select public.must((select not enabled and safety_category='urgent' from gh_private.safety_status),
  'unknown category also stops without copying free text');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.reject(format('select public.gh_respond(%L,''accept'')',current_setting('t.pend')),'gh_chat_off');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_board()->>'pilot'='false' and public.gh_board()#>>'{posts,0,body}'='نقاش تجريبي مستمر'
  and public.gh_board()->'reports'='[]' and public.gh_inbox()->'invitations'='[]'
  and not (public.gh_board() ? 'safety_id'), 'ordinary discussion readable, no incident details');
select public.reject('select public.gh_invite(gen_random_uuid())','gh_chat_off');
select public.gh_respond(current_setting('t.pend')::uuid,'cancel');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat2')),'gh_chat_off');
select public.reject(format('select public.gh_send(%L,''موقوف'')',current_setting('t.chat2')),'gh_chat_off');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.gh_review(current_setting('t.report2')::uuid,'suspend');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select set_config('t.safety_case',public.gh_my_cases()#>>'{0,id}',true);
select public.gh_appeal(current_setting('t.safety_case')::uuid,'أطلب مراجعة القرار');
reset role;
select public.must((select reports_waiting=0 and appeals_waiting=1 from gh_private.safety_status),
  'review still required');
select public.reject(format('select gh_private.safety_resume(%L,true,true,true)',current_setting('t.stop3')),
  'gh_review_pending');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.gh_decide_appeal(current_setting('t.safety_case')::uuid,'overturn');
reset role;
savepoint missing_reviewers;
delete from gh_private.moderators where member_id <> current_setting('t.mod')::uuid;
select public.reject(format('select gh_private.safety_resume(%L,true,true,true)',current_setting('t.stop3')),
  'gh_reviewers_required');
rollback to missing_reviewers;
release savepoint missing_reviewers;
select public.reject(format('select gh_private.safety_resume(%L,null,true,true)',current_setting('t.stop3')),
  'gh_checks_required');
select public.reject(format('select gh_private.safety_resume(%L,true,false,true)',current_setting('t.stop3')),
  'gh_checks_required');
select public.reject(format('select gh_private.safety_resume(%L,true,true,false)',current_setting('t.stop3')),
  'gh_checks_required');
select public.must((select not enabled from gh_private.safety_status), 'failed attempts keep stop');
select gh_private.safety_resume(current_setting('t.stop3')::uuid,true,true,true);
select public.reject(format('select gh_private.safety_resume(%L,true,true,true)',current_setting('t.stop3')),
  'gh_stale');
select public.must((select enabled and safety_id is null and safety_category is null
  and safety_since is null from gh_private.safety_status),'cleared stop metadata');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.must(public.gh_board()->>'pilot'='true' and public.gh_inbox()->'invitations'='[]',
  'resuming does not restore a closed conversation');
select public.reject(format('select public.gh_thread(%L)',current_setting('t.chat2')),'gh_missing');
reset role;
rollback to safety_drill;
release savepoint safety_drill;
select 'GHAREEB_SAFETY_PASS' as verification;
