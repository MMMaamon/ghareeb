-- The installation marker is the only public Ghareeb RPC. It is stable
-- across sessions, does not consult the user's identity and exposes no rows.
set local role anon;
do $test$
declare
  marker jsonb := public.gh_instance();
  actual uuid := (marker->>'instance_id')::uuid;
begin
  if actual is null or marker is distinct from jsonb_build_object(
    'app', 'ghareeb', 'api', 1, 'instance_id', actual
  ) or marker is distinct from public.gh_instance() then
    raise exception 'unexpected marker fields';
  end if;
  perform set_config('t.marker', marker::text, true);
  if has_schema_privilege(current_user, 'gh_private', 'usage') or exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname ~ '^gh_' and p.proname <> 'gh_instance'
       and has_function_privilege(current_user, p.oid, 'execute')
  ) then raise exception 'anonymous role can access community internals'; end if;
  if not exists (
    select 1 from pg_proc where oid = 'public.gh_instance()'::regprocedure
      and not prosecdef and provolatile = 'i' and proconfig @> array['search_path=""']
  ) then raise exception 'unexpected function permissions or search path'; end if;
end;
$test$;
set local role authenticated;
do $test$
begin
  if public.gh_instance() is distinct from current_setting('t.marker')::jsonb then
    raise exception 'different authenticated marker';
  end if;
end;
$test$;
reset role;
select 'GHAREEB_INSTANCE_PASS' as verification;
