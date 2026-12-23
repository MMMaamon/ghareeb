-- OPTIONAL. Install in a single transaction in the isolated local pilot only,
-- after closed_test.sql and appeals.sql. No client role or public RPC added.
do $guard$
begin
  if pg_catalog.to_regprocedure('public.gh_instance()') is null
     or pg_catalog.to_regclass('gh_private.pilot_switch') is null
     or pg_catalog.to_regclass('gh_private.appeal_cases') is null then
    raise exception 'gh_appeals_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":3,"appeals":true}'::jsonb) is not true then
    raise exception 'gh_appeals_required';
  end if;
end
$guard$;

-- Keep only the current stop. No copied evidence, reporter ID or free text.
-- A routine enable statement cannot undo an active emergency stop.
alter table gh_private.pilot_switch
  add column safety_id uuid,
  add column safety_category text check (safety_category in ('age','abuse','urgent')),
  add column safety_since timestamptz,
  add constraint safety_lock check (
    num_nonnulls(safety_id,safety_category,safety_since) in (0,3)
    and (not enabled or safety_id is null)
  );

-- Owner-only view. A reviewer count is a roster check only; an independent
-- reviewer must still be eligible under the appeal conflict rules.
create view gh_private.safety_status with (security_invoker=true) as
  select s.enabled, s.safety_id, s.safety_category, s.safety_since,
    (select count(*) from gh_private.reports where resolved_at is null) as reports_waiting,
    (select count(*) from gh_private.appeal_cases where reason is not null) as appeals_waiting,
    (select count(*) from gh_private.moderators r join gh_private.members m
         on m.id = r.member_id where m.suspended_at is null) as active_reviewers
  from gh_private.pilot_switch s where singleton;
revoke all on gh_private.safety_status from public, anon, authenticated;

-- Commit the stop independently of follow-up review. The existing row lock
-- in require_pilot() serializes this with accepting, inviting and sending.
-- Even a mistyped category pauses the service and never persists user input.
create function gh_private.safety_stop(p_category text default 'urgent') returns uuid
language plpgsql security invoker set search_path = '' as $$
declare ticket uuid;
begin
  update gh_private.pilot_switch
     set enabled=false, safety_id=gen_random_uuid(), safety_since=clock_timestamp(),
         safety_category=case when p_category in ('age','abuse') then p_category else 'urgent' end
   where singleton returning safety_id into strict ticket;
  return ticket;
end;
$$;

-- Re-check after locking the row. Any later stop supersedes all older tickets.
-- Do not skip report review, waive an appeal, unblock a pair or reopen a closed
-- thread here. Human checks are explicit attestations, not inferred from counts.
create function gh_private.safety_resume(
  p_ticket uuid, p_incident_reviewed boolean, p_tests_passed boolean, p_owner_approved boolean
) returns void language plpgsql security invoker set search_path = '' as $$
declare summary gh_private.safety_status;
begin
  perform 1 from gh_private.pilot_switch
    where singleton and not enabled and safety_id=p_ticket for update;
  if not found then raise exception 'gh_stale'; end if;
  if (p_incident_reviewed and p_tests_passed and p_owner_approved) is not true then
    raise exception 'gh_checks_required';
  end if;
  -- A writer either finishes before the checks or waits for the short resume
  -- transaction to finish. This is a lab procedure, never hold it for human input.
  lock table gh_private.reports, gh_private.appeal_cases, gh_private.moderators,
    gh_private.members in share mode nowait;
  select * into strict summary from gh_private.safety_status;
  if summary.reports_waiting <> 0 or summary.appeals_waiting <> 0 then
    raise exception 'gh_review_pending';
  end if;
  if summary.active_reviewers < 2 then raise exception 'gh_reviewers_required'; end if;
  update gh_private.pilot_switch
     set safety_id=null, safety_since=null, safety_category=null, enabled=true
   where singleton;
end;
$$;
revoke execute on function gh_private.safety_stop(text),
  gh_private.safety_resume(uuid,boolean,boolean,boolean) from public, anon, authenticated;
