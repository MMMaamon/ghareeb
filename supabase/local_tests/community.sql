insert into auth.users(id,phone,phone_confirmed_at) values
  ('00000000-0000-0000-0000-000000000001','201000000001',now()),
  ('00000000-0000-0000-0000-000000000002','201000000002',now()),
  ('00000000-0000-0000-0000-000000000003','201000000003',now()),
  ('00000000-0000-0000-0000-000000000004','201000000004',null),
  ('00000000-0000-0000-0000-000000000005','+201000000001',now());

-- Only for the disposable test cluster. Each assertion fails the transaction.
create function public.must(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'assertion failed: %', label; end if;
end;
$$;
create function public.reject(cmd text, label text) returns void language plpgsql as $$
begin
  begin
    execute cmd;
  exception when raise_exception then
    if sqlerrm = label then return; end if;
    raise;
  when insufficient_privilege then
    if label = 'denied' then return; end if;
    raise;
  end;
  raise exception 'expected failure % on %', label, cmd;
end;
$$;

set local role anon;
select public.reject('select public.gh_state()', 'denied');
select public.reject('select public.gh_join(current_date, 0, null)', 'denied');
set local role authenticated;
do $test$
begin
  perform public.must(current_user = 'authenticated', 'role active');
  perform public.reject('select public.gh_state()', 'gh_phone');
  perform public.reject('select * from gh_private.members', 'denied');
  perform public.reject('select * from gh_private.binding_key', 'denied');
  perform public.reject('select * from gh_private.reports', 'denied');
  perform public.reject('update gh_private.members set avatar = 1', 'denied');
  perform public.reject('select gh_private.actor()', 'denied');
  perform public.reject('select gh_private.profile(gen_random_uuid())', 'denied');
  perform public.reject('insert into gh_private.moderators values(gen_random_uuid())', 'denied');
  perform public.reject('insert into gh_private.posts default values', 'denied');
end
$test$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000004';
select public.reject('select public.gh_state()', 'gh_phone');
select public.reject($$select public.gh_join('1999-01-01',0,'بومة الليل')$$, 'gh_phone');

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
do $test$
declare
  today date := (now() at time zone 'UTC')::date;
  s jsonb;
  post_id uuid;
  member_id uuid;
  sample text;
begin
  perform public.must(public.gh_state()->'me' = 'null'::jsonb, 'no profile by default');
  perform public.reject($$select public.gh_publish('work','ask','قبل التسجيل',null)$$, 'gh_forbidden');
  perform public.reject(format('select public.gh_join(%L,0,%L)',
    (today - interval '18 years')::date + 1, 'بومة الليل'), 'gh_age');
  perform public.reject($$select public.gh_join(null,0,'بومة الليل')$$, 'gh_age');
  perform public.reject($$select public.gh_join('-infinity',0,'بومة الليل')$$, 'gh_age');
  perform public.reject($$select public.gh_join('1999-01-01',1,'بومة الليل')$$, 'gh_invalid');
  perform public.reject($$select public.gh_join('1999-01-01',9,'جديد')$$, 'gh_invalid');
  perform public.reject($$select public.gh_join('1999-01-01',0,'اسم حقيقي')$$, 'gh_invalid');
  perform public.gh_join((today - interval '18 years')::date,0,'بومة الليل');
  perform public.reject($$select public.gh_join('1999-01-01',1,'ثعلب فضولي')$$, 'gh_taken');
  s := public.gh_state();
  member_id := (s#>>'{me,id}')::uuid;
  perform public.must(s#>>'{me,name}' like 'بومة الليل %' and s#>>'{me,avatar}' = '0', 'persona locked');
  perform public.must(member_id::text <> current_setting('request.jwt.claim.sub'), 'pseudonym ID random');
  perform public.must(s::text !~ '(account_id|phone|birth|20100000000|00000000-0000-0000)', 'no private fields');
  perform public.reject(format('select public.gh_block(%L,true)',member_id), 'gh_forbidden');
  perform public.reject($$select public.gh_publish('anon','ask','أين مكان العمل؟',null)$$,'gh_invalid');
  perform public.reject($$select public.gh_publish('work','reply','أين مكان العمل؟',null)$$,'gh_missing');
  perform public.reject($$select public.gh_publish('work','ask',repeat('a',1201),null)$$, 'gh_invalid');
  perform public.reject($$select public.gh_publish('work','ask','   ',null)$$, 'gh_invalid');
  foreach sample in array array['يا كَــلْب','ي ا ح م ا ر','يا غَبـيييي','يا شرموطة','يا خول','إبن الكلب']
  loop
    perform public.reject(format('select public.gh_publish(''life'',''story'',%L,null)', sample), 'gh_abuse');
  end loop;
  foreach sample in array array['٠١٠ ١٢٣٤ ٥٦٧٨','01-22-33-44-55','۱۲۳۴۵۶۷۸۹',
      'https://example.org','mail@example.com','@myhandle','www.example.com']
  loop
    perform public.reject(format('select public.gh_publish(''life'',''story'',%L,null)', sample), 'gh_contact');
  end loop;
  perform public.gh_publish('work','ask','هل يمكن دخول مجال جديد في ٢٠٢٦؟',null);
  post_id := (public.gh_state()#>>'{posts,0,id}')::uuid;
  perform set_config('t.root_id', post_id::text, true);
  perform set_config('t.owner_id', member_id::text, true);
  perform public.reject(format('select public.gh_vote(%L)',post_id), 'gh_forbidden');
  perform public.reject(format('select public.gh_report(%L,''بلاغ'')',post_id), 'gh_forbidden');
end
$test$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000005';
select public.reject($$select public.gh_join('1999-01-01',1,'ثعلب فضولي')$$, 'gh_taken');

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $test$
declare
  root_id uuid := current_setting('t.root_id')::uuid;
  owner_id uuid := current_setting('t.owner_id')::uuid;
  item uuid;
  s jsonb;
begin
  perform public.gh_join('1999-01-01',0,'بومة الليل');
  s := public.gh_state();
  perform public.must(s#>>'{me,name}' <> (select x->>'name' from jsonb_array_elements(s->'members') x
      where x->>'id' = owner_id::text), 'unique tag');
  perform set_config('t.peer_id', s#>>'{me,id}', true);
  perform public.gh_vote(root_id);
  s := public.gh_state();
  perform public.must(s#>>'{posts,0,helpful}' = '1' and s#>>'{posts,0,voted}' = 'true', 'vote added');
  perform public.gh_vote(root_id);
  perform public.must(public.gh_state()#>>'{posts,0,helpful}' = '0', 'vote removed');
  perform public.gh_vote(root_id);
  perform public.gh_publish('life','reply','ابدأ بمشروع صغير', root_id);
  s := public.gh_state();
  item := (s#>>'{posts,1,id}')::uuid;
  perform public.must(s#>>'{posts,1,topic}' = 'work' and s#>>'{posts,1,parent_id}' = root_id::text,
      'reply belongs to root');
  perform public.reject(format('select public.gh_publish(''life'',''reply'',''تفاصيل'',%L)', item), 'gh_missing');
  perform public.reject(format('select public.gh_publish(''life'',''reply'',''يا كلب'',%L)', root_id), 'gh_abuse');
  for n in 2..10 loop perform public.gh_publish('work','reply','رد إضافي '||n, root_id); end loop;
  perform public.reject(format('select public.gh_publish(''life'',''reply'',''تفاصيل'',%L)', root_id), 'gh_limit');
  perform public.gh_block(owner_id,true);
  s := public.gh_state();
  perform public.must(s->'posts' = '[]'::jsonb and s#>>'{blocked,0,id}' = owner_id::text, 'block removes entire thread');
  perform public.reject(format('select public.gh_vote(%L)',root_id),'gh_missing');
  perform public.reject(format('select public.gh_report(%L,''بلاغ'')',root_id),'gh_missing');
  perform public.reject(format('select public.gh_publish(''work'',''reply'',''تفاصيل'',%L)',root_id),'gh_missing');
end
$test$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.must(jsonb_array_length(public.gh_state()->'posts') = 1, 'block reciprocal');
select public.must(public.gh_state()#>>'{me,points}' = '5', 'points from third-party helpful');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $test$
declare root_id uuid := current_setting('t.root_id')::uuid;
begin
  perform public.gh_block(current_setting('t.owner_id')::uuid,false);
  perform public.must(jsonb_array_length(public.gh_state()->'posts') = 11,'unblock restores replies');
  perform public.reject(format('select public.gh_report(%L,'' '')',root_id),'gh_invalid');
  perform public.reject(format('select public.gh_report(%L,repeat(''x'',201))',root_id),'gh_invalid');
  perform public.gh_report(root_id,'خصوصية');
  perform public.reject(format('select public.gh_report(%L,''بلاغ'')',root_id),'gh_duplicate');
  perform public.reject($$select public.gh_review(gen_random_uuid(),'dismiss')$$,'gh_forbidden');
  perform public.must(public.gh_state()->'reports' = '[]'::jsonb,'reporter cannot read queue');
end
$test$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.must(public.gh_state()->'reports' = '[]'::jsonb, 'target cannot read queue');
select public.gh_publish('money','story','تجربة من الواقع',null);
select public.gh_publish('mind','ask','هل تتغير عاداتنا مع الوقت؟',null);
select public.reject($$select public.gh_publish('life','ask','المشاركة الرابعة',null)$$,'gh_limit');

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.gh_join('1998-01-01', 7, 'باندا شارد');
reset role;
insert into gh_private.moderators select id from gh_private.members where account_id = auth.uid();
set local role authenticated;
do $test$
declare
  s jsonb := public.gh_state();
  r uuid := (s#>>'{reports,0,id}')::uuid;
begin
  perform public.must(s->>'moderator' = 'true' and s#>>'{reports,0,reason}' = 'خصوصية','queue visible to moderator');
  perform public.must(s::text !~ '(account_id|phone|birth|20100000000|00000000-0000-0000|reporter)', 'queue pseudonymous');
  perform public.reject(format('select public.gh_review(%L,''other'')',r),'gh_invalid');
  perform public.gh_review(r,'hide');
  perform public.reject(format('select public.gh_review(%L,''dismiss'')',r),'gh_missing');
  s := public.gh_state();
  perform public.must(jsonb_array_length(s->'posts') = 2 and s->'reports' = '[]'::jsonb,'hide cascades through replies');
  perform public.reject(format('select public.gh_vote(%L)',current_setting('t.root_id')),'gh_missing');
end
$test$;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.must(public.gh_state()#>>'{me,points}' = '0', 'hidden votes no longer contribute');
select public.reject($$select public.gh_publish('life','ask','المشاركة الرابعة',null)$$,'gh_limit');
reset role;
update gh_private.posts set created_at = now() - interval '25 hours' where id = current_setting('t.root_id')::uuid;
set local role authenticated;
select public.gh_publish('relations','story','بعد يوم كامل',null);
reset role;
update gh_private.members set created_at = now() - interval '8 days' where account_id = auth.uid();
set local role authenticated;
select public.gh_publish('life','story','بعد أسبوع',null);
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
select public.gh_report((public.gh_state()#>>'{posts,0,id}')::uuid,'البلاغ الثاني');
select public.gh_report((public.gh_state()#>>'{posts,1,id}')::uuid,'البلاغ الثالث');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
select public.gh_review((public.gh_state()#>>'{reports,0,id}')::uuid,'dismiss');
select public.must(jsonb_array_length(public.gh_state()->'posts') = 4, 'dismiss leaves content');
select public.gh_review((public.gh_state()#>>'{reports,0,id}')::uuid,'suspend');
select public.must(public.gh_state()->'posts' = '[]'::jsonb,'suspension hides all content');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
select public.reject('select public.gh_state()', 'gh_suspended');
select public.reject($$select public.gh_publish('life','story','محاولة أخرى',null)$$, 'gh_suspended');
reset role;
select public.must((select count(*) = 3 from gh_private.decisions), 'decisions audited');
update auth.users set phone = '201000000006' where id = '00000000-0000-0000-0000-000000000002';
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
set local role authenticated;
select public.reject('select public.gh_state()', 'gh_phone');
select public.reject($$select public.gh_publish('life','story','محاولة أخرى',null)$$,'gh_phone');
reset role;
select 'GHAREEB_COMMUNITY_PASS' as verification;
