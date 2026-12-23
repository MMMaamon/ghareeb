-- No real participants. All rows are rolled back on each independent install.
select public.must(current_setting('ghareeb.disposable_cluster',true)='yes','disposable challenge fixture');
savepoint challenge_checks;
reset role;
update gh_private.pilot_switch set enabled=true;
select set_config('t.share_day',a.day_id::text,true),set_config('t.share_prompt',s.id,true),
       set_config('t.share_choice',a.option_id,true),set_config('t.share_wrong',s.choices[2],true)
  from gh_private.answers a join gh_private.scenarios s on a.slot=s.slot
  where a.author_id=current_setting('t.id11')::uuid and a.day_id=current_setting('t.day')::date-1;
insert into gh_private.answers(day_id,author_id,option_id)
  values (current_setting('t.day')::date-6,current_setting('t.id11')::uuid,'other');
set local role anon;
select public.reject('select public.gh_create_challenge(null,null,true)','denied');
select public.reject('select public.gh_preview_challenge(null)','denied');
select public.reject('select public.gh_guess_challenge(null,null)','denied');
select public.reject('select public.gh_revoke_challenge(null)','denied');
set local role authenticated;
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000011';
select public.reject('select * from gh_private.challenges','denied');
select public.reject('update gh_private.challenge_switch set enabled=true','denied');
select public.reject('select gh_private.require_challenges()','denied');
select public.reject('select public.gh_create_challenge(null,null,true)','gh_challenge_off');
reset role;
update gh_private.challenge_switch set enabled=true;
set local role authenticated;
do $owner$
declare
  chosen date := current_setting('t.share_day')::date;
  choice text := current_setting('t.share_choice');
  token uuid;
begin
  perform public.reject(format('select public.gh_create_challenge(%L,%L,false)',chosen,choice),'gh_consent');
  perform public.reject(format('select public.gh_create_challenge(%L,%L,null)',chosen,choice),'gh_consent');
  perform public.reject(format('select public.gh_create_challenge(%L,%L,true)',chosen,current_setting('t.share_wrong')),'gh_missing');
  perform public.reject(format('select public.gh_create_challenge(%L,%L,true)',chosen-5,'other'),'gh_missing');
  perform public.reject(format('select public.gh_create_challenge(%L,%L,true)',chosen+1,current_setting('t.first')),'gh_missing');
  token := public.gh_create_challenge(chosen,choice,true);
  perform set_config('t.token',token::text,true);
  perform public.must(token<>public.gh_create_challenge(chosen,choice,true),'new random grant each time');
  perform public.gh_create_challenge(chosen,choice,true);
  perform public.reject(format('select public.gh_create_challenge(%L,%L,true)',chosen,choice),'gh_limit');
  perform public.reject(format('select public.gh_guess_challenge(%L,%L)',token,choice),'gh_missing');
end
$owner$;
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000002';
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_phone');
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000013';
select public.reject(format('select public.gh_create_challenge(%L,%L,true)',current_setting('t.share_day'),
                     current_setting('t.share_choice')),'gh_missing');
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),
                     current_setting('t.share_choice')),'gh_locked');
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000012';
select public.gh_revoke_challenge(current_setting('t.token')::uuid);
select public.must(public.gh_preview_challenge(current_setting('t.token')::uuid)=
    jsonb_build_object('scenario_id',current_setting('t.share_prompt')),'only prompt, foreign revocation ignored');
select public.reject('select public.gh_preview_challenge(gen_random_uuid())','gh_missing');
select public.reject(format('select public.gh_guess_challenge(%L,null)',current_setting('t.token')),'gh_invalid');
select public.reject(format('select public.gh_guess_challenge(%L,''other'')',current_setting('t.token')),'gh_invalid');
savepoint guest;
select public.gh_block(current_setting('t.id11')::uuid,true);
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
rollback to guest;
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000011';
select public.gh_block(current_setting('t.id12')::uuid,true);
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000012';
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_missing');
rollback to guest;
reset role;
update gh_private.challenges set created_at=clock_timestamp()-interval '24 hours';
set local role authenticated;
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_missing');
rollback to guest;
reset role;
update gh_private.answers set option_id=current_setting('t.share_wrong')
  where author_id=current_setting('t.id11')::uuid and day_id=current_setting('t.share_day')::date;
set local role authenticated;
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_missing');
rollback to guest;
reset role;
update gh_private.answers set hidden_at=now() where author_id=current_setting('t.id11')::uuid and day_id=current_setting('t.share_day')::date;
update gh_private.answers set hidden_at=null where author_id=current_setting('t.id11')::uuid and day_id=current_setting('t.share_day')::date;
set local role authenticated;
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
rollback to guest;
reset role;
update gh_private.members set suspended_at=now() where id=current_setting('t.id11')::uuid;
set local role authenticated;
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
rollback to guest;
reset role;
update gh_private.challenge_switch set enabled=false;
set local role authenticated;
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_challenge_off');
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_challenge_off');
rollback to guest;
reset role;
update gh_private.pilot_switch set enabled=false;
set local role authenticated;
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_chat_off');
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_chat_off');
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000011';
select public.gh_revoke_challenge(current_setting('t.token')::uuid);
reset role;
update gh_private.pilot_switch set enabled=true;
set local role authenticated;
set local request.jwt.claim.sub='00000000-0000-0000-0000-000000000012';
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
rollback to guest;
release savepoint guest;
select public.must(public.gh_guess_challenge(current_setting('t.token')::uuid,current_setting('t.share_wrong'))
  =jsonb_build_object('option_id',current_setting('t.share_choice')),'wrong guess returns only approved choice');
select public.reject(format('select public.gh_guess_challenge(%L,%L)',current_setting('t.token'),current_setting('t.share_choice')),'gh_missing');
select public.reject(format('select public.gh_preview_challenge(%L)',current_setting('t.token')),'gh_missing');
reset role;
delete from gh_private.answers where author_id=current_setting('t.id11')::uuid and day_id=current_setting('t.share_day')::date;
select public.must(not exists(select 1 from gh_private.challenges),'deleting answer removes all challenge grants');
rollback to challenge_checks;
release savepoint challenge_checks;
select 'GHAREEB_CHALLENGES_PASS' as verification;
