-- Only run after pilot.sql inside the throwaway run.sh transaction.
select public.must(current_setting('ghareeb.disposable_cluster',true)='yes','disposable appeals fixture');
select public.must(public.gh_instance() = current_setting('t.marker')::jsonb ||
                   '{"api":3,"appeals":true}'::jsonb,'same installation, optional appeals capability');
set local role anon;
select public.must(public.gh_instance()->>'appeals'='true','anonymous feature detection only');
select public.reject('select public.gh_my_cases()','denied');
select public.reject('select public.gh_appeal_queue()','denied');
select public.reject('select public.gh_appeal(null,null)','denied');
select public.reject('select public.gh_decide_appeal(null,null)','denied');
set local role authenticated;
select public.reject('select * from gh_private.appeal_cases','denied');
select public.reject('select * from gh_private.appeal_outcomes','denied');
select public.reject('select * from gh_private.case_cards','denied');
select public.reject('select gh_private.eligible_appeal_ids(null)','denied');
select public.reject('select gh_private.appellant()','denied');
select public.reject('select gh_private.pilot_review(null,null)','denied');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
select public.reject('select public.gh_my_cases()','gh_phone');
select public.reject('select public.gh_appeal(null,null)','gh_phone');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(public.gh_my_cases()='[]','no backfill of previous decisions');
select public.reject('select public.gh_appeal_queue()','gh_forbidden');
select public.reject('select public.gh_decide_appeal(null,null)','gh_forbidden');
-- A report on a new message, with a second unrelated message in the thread.
select public.gh_invite(current_setting('t.id13')::uuid);
select set_config('t.chat2',public.gh_inbox()#>>'{invitations,0,id}',true);
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.gh_respond(current_setting('t.chat2')::uuid,'accept');
select public.gh_send(current_setting('t.chat2')::uuid,'رسالة أخرى مخفية عن المراجعين');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.gh_send(current_setting('t.chat2')::uuid,'النص محل الاعتراض');
select set_config('t.specific',public.gh_thread(current_setting('t.chat2')::uuid)#>>'{1,id}',true);
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.gh_report_message(current_setting('t.specific')::uuid,'سبب البلاغ الأصلي');
reset role;
-- Give three different fictional profiles moderator rights, including the
-- sanctioned author and reporter to test conflict-of-interest checks.
insert into gh_private.moderators(member_id) values (current_setting('t.id11')::uuid),
  (current_setting('t.id13')::uuid),(current_setting('t.id14')::uuid);
update gh_private.pilot_switch set enabled=false;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select set_config('t.report2',public.gh_board()#>>'{reports,0,id}',true);
savepoint sanctions;
select public.gh_review(current_setting('t.report2')::uuid,'suspend');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.reject('select public.gh_board()','gh_suspended');
select public.reject('select public.gh_appeal_queue()','gh_suspended');
select public.reject('select public.gh_inbox()','gh_suspended');
select set_config('t.case',public.gh_my_cases()#>>'{0,id}',true);
do $mine$
declare
  item jsonb := public.gh_my_cases()->0;
  ticket uuid := current_setting('t.case')::uuid;
begin
  perform public.must(item->>'action'='suspend' and item->>'target'='message'
    and item->>'status'='available' and item->>'id'<>current_setting('t.report2')
    and item-array['id','target','action','status','created_at','submitted_at','resolved_at']='{}',
    'minimal case card available during suspension');
  perform public.reject(format('select public.gh_appeal(%L,null)',ticket),'gh_invalid');
  perform public.reject(format('select public.gh_appeal(%L,repeat(''a'',281))',ticket),'gh_invalid');
  perform public.reject(format('select public.gh_appeal(%L,''test@example.com'')',ticket),'gh_contact');
  perform public.reject(format('select public.gh_appeal(%L,''يا كلب'')',ticket),'gh_abuse');
  perform public.gh_appeal(ticket,'  راجع المعنى من فضلك  ');
  perform public.reject(format('select public.gh_appeal(%L,''تغيير'')',ticket),'gh_duplicate');
  perform public.must(public.gh_my_cases()#>>'{0,status}'='pending'
    and not ((public.gh_my_cases()->0) ? 'reason'),'submitted status, no copied reason');
end
$mine$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.must(public.gh_my_cases()='[]','tickets private by subject');
select public.reject(format('select public.gh_appeal(%L,''شخص آخر'')',current_setting('t.case')),'gh_missing');
do $conflict$
declare
  account text;
begin
  foreach account in array array['00000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000013']
  loop
    perform set_config('request.jwt.claim.sub',account,true);
    perform public.must(public.gh_appeal_queue()='[]','original moderator and reporter excluded');
    perform public.reject(format('select public.gh_decide_appeal(%L,''uphold'')',
      current_setting('t.case')),'gh_missing');
  end loop;
end
$conflict$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
do $second$
declare
  q jsonb := public.gh_appeal_queue();
begin
  perform public.must(jsonb_array_length(q)=1 and q#>>'{0,reason}'='راجع المعنى من فضلك'
    and q#>>'{0,body}'='النص محل الاعتراض' and q#>>'{0,id}'=current_setting('t.case')
    and q::text !~ '(سبب البلاغ الأصلي|رسالة أخرى|moderator|report|sender|member|subject|phone|invitation)',
    'second moderator sees only appeal and targeted evidence while messaging is paused');
  perform public.reject(format('select public.gh_decide_appeal(%L,''delete'')',
      current_setting('t.case')),'gh_invalid');
  perform public.reject(format('select public.gh_decide_appeal(%L,null)',
      current_setting('t.case')),'gh_invalid');
end
$second$;
savepoint before_resolution;
reset role;
update gh_private.members set suspended_at=now() where id=current_setting('t.id11')::uuid;
set local role authenticated;
select public.reject(format('select public.gh_decide_appeal(%L,''overturn'')',current_setting('t.case')),'gh_stale');
select public.must(jsonb_array_length(public.gh_appeal_queue())=1,'stale reversal is atomic');
rollback to before_resolution;
select public.gh_decide_appeal(current_setting('t.case')::uuid,'uphold');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.reject('select public.gh_board()','gh_suspended');
select public.must(public.gh_my_cases()#>>'{0,status}'='upheld','upheld suspension');
rollback to before_resolution;
reset role;
delete from auth.users where id='00000000-0000-0000-0000-000000000013';
set local role authenticated;
select public.must(public.gh_appeal_queue()#>'{0,body}'='null','no retained evidence after peer deletion');
select public.gh_decide_appeal(current_setting('t.case')::uuid,'overturn');
rollback to before_resolution;
release savepoint before_resolution;

select public.gh_decide_appeal(current_setting('t.case')::uuid,'overturn');
select public.must(public.gh_appeal_queue()='[]','decided cases leave queue');
select public.reject(format('select public.gh_decide_appeal(%L,''uphold'')',current_setting('t.case')),'gh_missing');
reset role;
select public.must((select reason is null and submitted_at is not null from gh_private.appeal_cases
   where id=current_setting('t.case')::uuid) and (select status='closed' from gh_private.invitations
   where id=current_setting('t.chat2')::uuid),'reason cleared and conversations remain closed');
update gh_private.pilot_switch set enabled=true;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(public.gh_board()->>'pilot'='true' and public.gh_inbox()->'invitations'='[]'
  and public.gh_my_cases()#>>'{0,status}'='overturned','account reinstated without restoring chat');
select public.reject(format('select public.gh_appeal(%L,''تكرار'')',current_setting('t.case')),'gh_duplicate');
reset role;
delete from auth.users where id='00000000-0000-0000-0000-000000000011';
select public.must(not exists(select 1 from gh_private.appeal_cases)
   and (select outcome='overturned' and reviewer_id=current_setting('t.id14')::uuid
     from gh_private.appeal_outcomes where report_id=current_setting('t.report2')::uuid),
   'deletion removes personal case and preserves separate audit');
rollback to sanctions;
select public.gh_review(current_setting('t.report2')::uuid,'dismiss');
reset role;
select public.must(not exists(select 1 from gh_private.appeal_cases),'no appeal for dismiss');
rollback to sanctions;
select public.gh_review(current_setting('t.report2')::uuid,'hide');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select set_config('t.case',public.gh_my_cases()#>>'{0,id}',true);
select public.gh_appeal(current_setting('t.case')::uuid,'الموضوع يخصني');
select public.must(public.gh_appeal_queue()='[]','even a moderator cannot review a personal case');
select public.reject(format('select public.gh_decide_appeal(%L,''overturn'')',current_setting('t.case')),'gh_missing');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.gh_decide_appeal(current_setting('t.case')::uuid,'overturn');
reset role;
select public.must((select hidden_at is null and sanction_ticket is null from gh_private.messages
                    where id=current_setting('t.specific')::uuid),'targeted message restored');
rollback to sanctions;
release savepoint sanctions;
reset role;
-- The same workflow handles hidden posts and answers. A duplicate report
-- cannot replace an existing hold ticket on another moderator's behalf.
savepoint content_checks;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.gh_publish('life','story','كلمات تستحق المراجعة',null);
select set_config('t.post2',public.gh_board()#>>'{posts,0,id}',true);
select public.gh_answer_scenario(current_setting('t.day')::date,current_setting('t.first'),'ملاحظة تخص الاعتراض فقط');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000012';
select public.gh_report(current_setting('t.post2')::uuid,'بلاغ مراجعة آخر');
select public.gh_report_scenario(current_setting('t.day') || ':' || current_setting('t.id13'),'بلاغ عن اختيار');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000014';
select public.gh_report(current_setting('t.post2')::uuid,'بلاغ متزامن');
reset role;
select set_config('t.post_report',id::text,true) from gh_private.reports
  where post_id=current_setting('t.post2')::uuid and reporter_id=current_setting('t.id12')::uuid;
select set_config('t.dup_report',id::text,true) from gh_private.reports
  where post_id=current_setting('t.post2')::uuid and reporter_id=current_setting('t.id14')::uuid;
select set_config('t.answer_report',id::text,true) from gh_private.reports
  where answer_author=current_setting('t.id13')::uuid and reporter_id=current_setting('t.id12')::uuid;
set local role authenticated;
select public.reject(format('select public.gh_review(%L,''hide'')',current_setting('t.dup_report')),'gh_forbidden');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.gh_review(current_setting('t.post_report')::uuid,'hide');
select public.reject(format('select public.gh_review(%L,''hide'')',current_setting('t.dup_report')),'gh_duplicate');
select public.gh_review(current_setting('t.dup_report')::uuid,'dismiss');
select public.gh_review(current_setting('t.answer_report')::uuid,'hide');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.must(jsonb_array_length(public.gh_my_cases())=2,'one case per active hold');
select public.gh_appeal((ticket->>'id')::uuid,'اعتراض على إخفاء المحتوى')
  from jsonb_array_elements(public.gh_my_cases()) ticket;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
select public.must(exists(select 1 from jsonb_array_elements(public.gh_appeal_queue()) q
  where q->>'target'='answer' and q->>'day_id'=current_setting('t.day')
    and (q->>'fortnight_since')::date >= date '2026-12-24'
    and q->>'option_id'=current_setting('t.first') and q->>'body'='ملاحظة تخص الاعتراض فقط')
  and exists(select 1 from jsonb_array_elements(public.gh_appeal_queue()) q
  where q->>'target'='post' and q->>'body'='كلمات تستحق المراجعة' and not (q ? 'day_id')),
  'only reported answer gets question context');
select public.gh_decide_appeal((ticket->>'id')::uuid,'overturn')
  from jsonb_array_elements(public.gh_appeal_queue()) ticket;
reset role;
select public.must((select hidden_at is null from gh_private.posts where id=current_setting('t.post2')::uuid)
    and (select hidden_at is null from gh_private.answers
          where author_id=current_setting('t.id13')::uuid and day_id=current_setting('t.day')::date)
    and (select count(*)=2 from gh_private.appeal_outcomes where outcome='overturned'),
    'post and answer restored, both independent verdicts audited');
rollback to content_checks;
release savepoint content_checks;
select 'GHAREEB_APPEALS_PASS' as verification;
