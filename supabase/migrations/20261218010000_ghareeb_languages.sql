-- Optional API 3 text compatibility update. Apply atomically after fortnight.
-- Replacing the private function preserves its identity, owner and grants.
-- No existing content, account, or installation marker is rewritten.
do $guard$
begin
  if pg_catalog.to_regprocedure('public.gh_instance()') is null or
     pg_catalog.to_regprocedure('gh_private.checked_text(text,integer)') is null or
     pg_catalog.to_regprocedure('gh_private.fortnight_start()') is null or
     pg_catalog.to_regclass('gh_private.answers') is null then
    raise exception 'gh_instance_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":3}'::jsonb) is not true or
     (public.gh_instance()->>'instance_id')::uuid is null then
    raise exception 'gh_instance_required';
  end if;
end
$guard$;

-- NFKC handles presentation forms. Arabic and Persian digits, invisible
-- controls, elongation, common substitutions and separated letters normalize
-- before screening. These are heuristics; reports remain necessary.
create or replace function gh_private.checked_text(raw text, max_len int) returns text
language plpgsql immutable set search_path = '' as $$
declare
  body text;
  plain text;
  compact text;
begin
  if raw is null or char_length(raw) > max_len then raise exception 'gh_invalid'; end if;
  body := btrim(regexp_replace(normalize(raw, NFKC), U&'[\200B-\200F\202A-\202E\2060-\206F\FEFF]', '', 'g'), E' \t\r\n');
  if char_length(body) not between 1 and max_len then raise exception 'gh_invalid'; end if;
  plain := translate(lower(body), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹أإآٱىؤئةکگپچ',
                                   '01234567890123456789اااايويهككبت');
  plain := regexp_replace(plain collate "C", '[ـً-ٰٟۖ-ۭ]', '', 'g');
  -- Keep the meaningful-character test independent of the database locale.
  -- Add accented Latin, Cyrillic, Han (including Extension A), Hangul
  -- syllables and jamo. Exclude the two invisible Hangul fillers.
  if plain collate "C" !~ U&'[ء-يa-z0-9\00C0-\00D6\00D8-\00F6\00F8-\024F\1E00-\1EFF\0400-\0481\048A-\052F\3400-\4DBF\4E00-\9FFF\AC00-\D7A3\1100-\115E\1161-\11FF]'
    then raise exception 'gh_invalid'; end if;
  if plain ~ '(@|https?[[:space:]]*:|www[.]|[.]((com|net|org|io|me|ly|co|eg|app|dev|info|link|xyz))([^a-z]|$)|([0-9][[:space:]()_.+/-]*){7})'
    then raise exception 'gh_contact'; end if;
  compact := regexp_replace(plain collate "C", '[^ء-يa-z]', '', 'g');
  compact := regexp_replace(compact, '(.)\1+', '\1', 'g');
  if compact ~ '(كسمك|كسامك|كسمامك|ابنمتناك|متناك|ابنوسخه|ابنالوسخه|ابنشرموطه|شرموط|ياعرص|ياخول|قحبه|ياحمار|ياكلب|ياغبي|يابهيم|يامغفل|ياوسخ|يازباله|ياحقير|ياحيوان|يلعنابوك|يلعنامك|ياعبيط|fuckyou|bitch)'
    or plain collate "C" ~ '(^|[^ء-ي])(خول|عرص|غبي|حقير|وسخ|عبيط|بضان|احا|ابن الكلب)([^ء-ي]|$)'
    then raise exception 'gh_abuse'; end if;
  return body;
end;
$$;
