-- OPTIONAL disposable local pilot, installed atomically after closed_test.sql.
-- No implicit backfill: only enforcement actions taken after installation get
-- an appeal ticket. This does not switch messaging on or provision moderators.
do $guard$
begin
  if pg_catalog.to_regprocedure('gh_private.pilot_review(uuid,text)') is null
     or pg_catalog.to_regprocedure('public.gh_instance()') is null
     or pg_catalog.to_regclass('gh_private.messages') is null then
    raise exception 'gh_pilot_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":3}'::jsonb) is not true then
    raise exception 'gh_pilot_required';
  end if;
end
$guard$;

-- The private appeal text exists only while a case awaits a second reviewer.
-- A case belongs to its sanctioned member, independently of reporter deletion.
create table gh_private.appeal_cases (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null unique references gh_private.decisions(report_id),
  subject_id uuid not null references gh_private.members on delete cascade,
  target text not null check (target in ('post','answer','message')),
  created_at timestamptz not null default clock_timestamp(),
  submitted_at timestamptz,
  reason text check (reason is null or (submitted_at is not null and char_length(reason) between 1 and 280))
);
create index cases_by_subject on gh_private.appeal_cases(subject_id,created_at desc,id desc);
create index pending_appeals on gh_private.appeal_cases(submitted_at,id) where reason is not null;
-- Keep just decision metadata after account deletion. Never store appeal text
-- or a copy of the reported item, reporter ID or appellant ID in this audit.
create table gh_private.appeal_outcomes (
  report_id uuid primary key references gh_private.decisions(report_id),
  reviewer_id uuid not null,
  outcome text not null check (outcome in ('upheld','overturned')),
  resolved_at timestamptz not null default clock_timestamp()
);
alter table gh_private.appeal_cases enable row level security;
alter table gh_private.appeal_outcomes enable row level security;

-- A reversal must match the original hold, even if an administrator has
-- independently updated it in the same transaction, or the report disappeared.
-- Clear the marker on EVERY change to suspension / visibility, and issue a
-- fresh one after applying a validated enforcement action.
alter table gh_private.members add column sanction_ticket uuid;
alter table gh_private.posts add column sanction_ticket uuid;
alter table gh_private.answers add column sanction_ticket uuid;
alter table gh_private.messages add column sanction_ticket uuid;
create unique index member_ticket on gh_private.members(sanction_ticket) where sanction_ticket is not null;
create unique index post_ticket on gh_private.posts(sanction_ticket) where sanction_ticket is not null;
create unique index answer_ticket on gh_private.answers(sanction_ticket) where sanction_ticket is not null;
create unique index message_ticket on gh_private.messages(sanction_ticket) where sanction_ticket is not null;
create function gh_private.clear_hold_ticket() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.sanction_ticket := null;
  return new;
end;
$$;
create trigger clear_hold_ticket before update of suspended_at on gh_private.members
  for each row execute function gh_private.clear_hold_ticket();
create trigger clear_hold_ticket before update of hidden_at on gh_private.posts
  for each row execute function gh_private.clear_hold_ticket();
create trigger clear_hold_ticket before update of hidden_at on gh_private.answers
  for each row execute function gh_private.clear_hold_ticket();
create trigger clear_hold_ticket before update of hidden_at on gh_private.messages
  for each row execute function gh_private.clear_hold_ticket();

create function gh_private.review_with_case(p_report uuid,p_action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  item gh_private.reports;
  affected uuid;
  ticket uuid;
  kind text;
begin
  perform 1 from gh_private.moderators where member_id=who for share;
  if not found then raise exception 'gh_forbidden'; end if;
  select * into item from gh_private.reports where id=p_report and resolved_at is null for update;
  if not found then raise exception 'gh_missing'; end if;
  if who=item.reporter_id then raise exception 'gh_forbidden'; end if;
  if p_action='dismiss' then
    perform gh_private.pilot_review(p_report,p_action);
    return;
  end if;
  if p_action is null or p_action not in ('hide','suspend') then raise exception 'gh_invalid'; end if;
  if item.post_id is not null then
    kind := 'post';
    select author_id into affected from gh_private.posts where id=item.post_id;
  elsif item.message_id is not null then
    kind := 'message';
    select sender_id into affected from gh_private.messages where id=item.message_id;
  else
    kind := 'answer';
    affected := item.answer_author;
  end if;
  if affected is null or who=affected then raise exception 'gh_forbidden'; end if;

  -- Serialize overlapping sanctions from distinct reports. Never replace an
  -- active hold's ticket. A moderator can dismiss an already-handled report.
  if p_action='suspend' then
    perform 1 from gh_private.members where id=affected and suspended_at is null for update;
  elsif kind='post' then
    perform 1 from gh_private.posts where id=item.post_id and hidden_at is null for update;
  elsif kind='message' then
    perform 1 from gh_private.messages where id=item.message_id and hidden_at is null for update;
  else
    perform 1 from gh_private.answers
      where (day_id,author_id)=(item.answer_day,affected) and hidden_at is null for update;
  end if;
  if not found then raise exception 'gh_duplicate'; end if;
  perform gh_private.pilot_review(p_report,p_action);
  insert into gh_private.appeal_cases(report_id,subject_id,target) values (p_report,affected,kind)
    returning id into ticket;
  if p_action='suspend' then
    update gh_private.members set sanction_ticket=ticket where id=affected;
  elsif kind='post' then
    update gh_private.posts set sanction_ticket=ticket where id=item.post_id;
  elsif kind='message' then
    update gh_private.messages set sanction_ticket=ticket where id=item.message_id;
  else
    update gh_private.answers set sanction_ticket=ticket
      where (day_id,author_id)=(item.answer_day,affected);
  end if;
end;
$$;

-- This identity check intentionally permits a suspended member to access
-- only their own tickets. The normal actor/board/thread checks are unchanged.
create function gh_private.appellant() returns uuid
language plpgsql stable set search_path = '' as $$
declare
  who gh_private.members;
  binding bytea := gh_private.phone_binding();
begin
  select * into who from gh_private.members where account_id=auth.uid();
  if who.id is null then raise exception 'gh_forbidden'; end if;
  if who.phone_binding is distinct from binding then raise exception 'gh_phone'; end if;
  return who.id;
end;
$$;
create view gh_private.case_cards with (security_invoker=true) as
  select c.id,c.subject_id,c.report_id,c.created_at,c.submitted_at,
    jsonb_build_object('id',c.id,'target',c.target,'action',d.action,
      'status',coalesce(o.outcome,case when c.submitted_at is null then 'available' else 'pending' end),
      'created_at',c.created_at,'submitted_at',c.submitted_at,'resolved_at',o.resolved_at) as card
  from gh_private.appeal_cases c
  join gh_private.decisions d on d.report_id=c.report_id
  left join gh_private.appeal_outcomes o on o.report_id=c.report_id;
create function gh_private.my_cases() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare who uuid := gh_private.appellant();
begin
  return (select coalesce(jsonb_agg(card order by created_at desc,id desc),'[]'::jsonb)
    from (select card,created_at,id from gh_private.case_cards where subject_id=who
           order by created_at desc,id desc limit 50) items);
end;
$$;
create function gh_private.appeal(p_case uuid,p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.appellant();
  item gh_private.appeal_cases;
begin
  select * into item from gh_private.appeal_cases where id=p_case and subject_id=who for update;
  if not found then raise exception 'gh_missing'; end if;
  if item.submitted_at is not null then raise exception 'gh_duplicate'; end if;
  update gh_private.appeal_cases set submitted_at=clock_timestamp(),
      reason=gh_private.checked_text(p_reason,280) where id=p_case;
end;
$$;

-- The same eligibility predicate controls both listing and deciding a case.
create function gh_private.eligible_appeal_ids(who uuid) returns setof uuid
language sql stable set search_path = '' as $$
  select c.id from gh_private.appeal_cases c
    join gh_private.decisions d on d.report_id=c.report_id
    left join gh_private.reports r on r.id=c.report_id
   where c.reason is not null and c.subject_id <> who and d.moderator_id <> who
     and r.reporter_id is distinct from who;
$$;
create function gh_private.appeal_queue() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare who uuid := gh_private.pilot_self();
begin
  if not exists(select 1 from gh_private.moderators where member_id=who)
     then raise exception 'gh_forbidden'; end if;
  return (select coalesce(jsonb_agg(entry order by submitted_at,id),'[]'::jsonb)
    from (
      select c.submitted_at,c.id,v.card || jsonb_build_object('reason',c.reason,
        'body',coalesce(p.body,m.body,a.note)) ||
        case when a.day_id is null then '{}'::jsonb
          else jsonb_build_object('day_id',a.day_id,'option_id',a.option_id,
                                  'fortnight_since',gh_private.fortnight_start()) end as entry
        from gh_private.appeal_cases c
        join gh_private.case_cards v on v.id=c.id
        left join gh_private.reports r on r.id=c.report_id
        left join gh_private.posts p on p.id=r.post_id
        left join gh_private.messages m on m.id=r.message_id
        left join gh_private.answers a on (a.day_id,a.author_id)=(r.answer_day,r.answer_author)
       where c.id in (select gh_private.eligible_appeal_ids(who))
       order by c.submitted_at,c.id limit 50
    ) pending);
end;
$$;

create function gh_private.decide_appeal(p_case uuid,p_decision text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  item gh_private.appeal_cases;
  original text;
begin
  perform 1 from gh_private.moderators where member_id=who for share;
  if not found then raise exception 'gh_forbidden'; end if;
  if p_decision is null or p_decision not in ('uphold','overturn') then raise exception 'gh_invalid'; end if;
  -- Recheck the pending flag on the locked row, including after a concurrent
  -- reviewer committed. A second verdict cannot change the first.
  select * into item from gh_private.appeal_cases where id=p_case and reason is not null
      and id in (select gh_private.eligible_appeal_ids(who)) for update;
  if not found then raise exception 'gh_missing'; end if;
  if p_decision='overturn' then
    select action into original from gh_private.decisions where report_id=item.report_id;
    if original='suspend' then
      update gh_private.members set suspended_at=null
        where id=item.subject_id and sanction_ticket=item.id and suspended_at is not null;
    elsif item.target='post' then
      update gh_private.posts set hidden_at=null
        where author_id=item.subject_id and sanction_ticket=item.id and hidden_at is not null;
    elsif item.target='message' then
      update gh_private.messages set hidden_at=null
        where sender_id=item.subject_id and sanction_ticket=item.id and hidden_at is not null;
    else
      update gh_private.answers set hidden_at=null
        where author_id=item.subject_id and sanction_ticket=item.id and hidden_at is not null;
    end if;
    if not found then raise exception 'gh_stale'; end if;
  end if;
  insert into gh_private.appeal_outcomes(report_id,reviewer_id,outcome) values
    (item.report_id,who,case when p_decision='uphold' then 'upheld' else 'overturned' end);
  update gh_private.appeal_cases set reason=null where id=item.id;
end;
$$;

create or replace function public.gh_review(p_report uuid,p_action text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.review_with_case(p_report,p_action);
$$;
create function public.gh_my_cases() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.my_cases();
$$;
create function public.gh_appeal(p_case uuid,p_reason text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.appeal(p_case,p_reason);
$$;
create function public.gh_appeal_queue() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.appeal_queue();
$$;
create function public.gh_decide_appeal(p_case uuid,p_decision text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.decide_appeal(p_case,p_decision);
$$;
revoke all on gh_private.appeal_cases, gh_private.appeal_outcomes, gh_private.case_cards
  from public, anon, authenticated;
revoke execute on function gh_private.pilot_review(uuid,text), gh_private.clear_hold_ticket(),
  gh_private.appellant(), gh_private.eligible_appeal_ids(uuid), gh_private.review_with_case(uuid,text),
  gh_private.my_cases(), gh_private.appeal(uuid,text), gh_private.appeal_queue(),
  gh_private.decide_appeal(uuid,text), public.gh_my_cases(), public.gh_appeal(uuid,text),
  public.gh_appeal_queue(), public.gh_decide_appeal(uuid,text) from public, anon, authenticated;
grant execute on function gh_private.review_with_case(uuid,text),
  gh_private.my_cases(), gh_private.appeal(uuid,text), gh_private.appeal_queue(),
  gh_private.decide_appeal(uuid,text), public.gh_my_cases(), public.gh_appeal(uuid,text),
  public.gh_appeal_queue(), public.gh_decide_appeal(uuid,text) to authenticated;

-- Add a capability to this isolated installation. Preserve both the API and
-- its installation-specific identity. This marker never grants permissions.
do $marker$
begin
  execute pg_catalog.format($ddl$
    create or replace function public.gh_instance() returns jsonb
      language sql immutable parallel safe security invoker set search_path = ''
      as $body$ select %L::pg_catalog.jsonb $body$
  $ddl$, public.gh_instance() || '{"appeals":true}'::jsonb);
end
$marker$;
