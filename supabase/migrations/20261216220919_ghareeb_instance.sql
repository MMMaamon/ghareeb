-- A persistent, public, non-secret installation marker. Never use this value
-- for authorization. The app checks it before opening an Auth session.
do $install$
declare
  marker jsonb;
begin
  if pg_catalog.to_regclass('gh_private.members') is null
     or pg_catalog.to_regclass('gh_private.binding_key') is null
     or exists (
       select 1 from pg_catalog.unnest(array[
         'public.gh_state()',
         'public.gh_join(date,integer,text)',
         'public.gh_publish(text,text,text,uuid)',
         'public.gh_vote(uuid)',
         'public.gh_block(uuid,boolean)',
         'public.gh_report(uuid,text)',
         'public.gh_review(uuid,text)'
       ]) as required(signature)
       where pg_catalog.to_regprocedure(required.signature) is null
     ) then
    raise exception 'gh_community_required';
  end if;

  -- Generate exactly once, using core PostgreSQL. The function reads only a
  -- literal, so it needs neither private-schema access nor a definer role.
  marker := pg_catalog.jsonb_build_object(
    'app', 'ghareeb', 'api', 1, 'instance_id', pg_catalog.gen_random_uuid()
  );
  execute pg_catalog.format($ddl$
    create function public.gh_instance() returns jsonb
      language sql immutable parallel safe security invoker set search_path = ''
      as $body$ select %L::pg_catalog.jsonb $body$
  $ddl$, marker);
  revoke execute on function public.gh_instance() from public, anon, authenticated;
  grant execute on function public.gh_instance() to anon, authenticated;
end
$install$;
