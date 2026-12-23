-- This suite runs in the disposable cluster inside the install transaction.
savepoint language_checks;
select public.must(public.gh_instance() = current_setting('t.marker')::jsonb || '{"api":3}'::jsonb,
                   'language update preserves API and installation identity');
select public.must(exists (
  select 1 from pg_catalog.pg_proc p join original_checker old on p.oid = old.oid
  where p.oid = 'gh_private.checked_text(text,integer)'::regprocedure
    and p.proowner = old.proowner and p.proacl is not distinct from old.proacl
    and p.proconfig is not distinct from old.proconfig
    and p.provolatile = 'i' and not p.prosecdef
), 'checker identity, owner, ACL, search path and invoker semantics unchanged');

do $languages$
declare
  sample text;
begin
  foreach sample in array array[
    'أهلاً', 'Hello', 'Ça va ?', 'İyi günler', '¿Cómo estás?', 'Grüße',
    'Привет, мир!', '你好，世界！', '안녕하세요', 'É', 'Ş', 'Ñ', 'ß', 'Ё', '㐀', '中', '한'
  ] loop
    perform public.must(gh_private.checked_text(sample, 280) = normalize(sample, NFKC),
                        'valid language sample: ' || sample);
  end loop;
  perform public.must(gh_private.checked_text(U&' \200B\FF21\202E\FEFFe\0301 ', 280) = 'Aé',
                      'NFKC, invisible control removal and trimming');
  perform public.must(gh_private.checked_text(repeat('文', 1200), 1200) = repeat('文', 1200)
    and gh_private.checked_text(repeat('글', 280), 280) = repeat('글', 280),
    'length measured in characters');
  foreach sample in array array[
    null, '', E' \t\r\n ', '？！', '🙂', U&'\200B\2060\FEFF', U&'\3164',
    repeat('я', 281), repeat(' ', 280) || '글', repeat('ﬃ', 94)
  ] loop
    perform public.reject(format('select gh_private.checked_text(%L,280)', sample),'gh_invalid');
  end loop;
  foreach sample in array array[
    '你好 123-4567', 'Привет ٠١٠ ١٢٣٤ ٥٦٧٨', '안녕 ۱۲۳۴۵۶۷۸۹',
    '电话 １２３４５６７', 'тест＠друг', '你好 HTTPS://example.org',
    '연락 www.example.com', U&'你好 exam\200Bple.com'
  ] loop
    perform public.reject(format('select gh_private.checked_text(%L,280)', sample),'gh_contact');
  end loop;
  foreach sample in array array['你好 يا كَــلْب', 'يا غَبـيييي', '안녕 B I T C H', 'я ｆｕｃｋ ｙｏｕ'] loop
    perform public.reject(format('select gh_private.checked_text(%L,280)', sample),'gh_abuse');
  end loop;
end
$languages$;

set local role anon;
select public.reject($$select gh_private.checked_text('你好',280)$$, 'denied');
set local role authenticated;
select public.reject($$select gh_private.checked_text('你好',280)$$, 'denied');
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000013';
select public.reject($$select public.gh_publish('life','story',repeat('文',1201),null)$$, 'gh_invalid');
select public.reject($$select public.gh_publish('life','story','你好＠朋友',null)$$, 'gh_contact');
select public.gh_publish('life','story','Как дела?',null);
select public.must(exists (select 1 from jsonb_array_elements(public.gh_board()->'posts') p
                            where p->>'body' = 'Как дела?'), 'Cyrillic post round trip');
select public.reject($$select public.gh_answer_scenario(current_setting('t.day')::date,
                        current_setting('t.first'),repeat('한',281))$$, 'gh_invalid');
select public.gh_answer_scenario(current_setting('t.day')::date,current_setting('t.first'),'你好 안녕하세요');
select public.must(public.gh_board()#>>'{mine,note}' = '你好 안녕하세요', 'Han and Hangul answer round trip');
rollback to language_checks;
release savepoint language_checks;
select 'GHAREEB_LANGUAGES_PASS' as verification;
