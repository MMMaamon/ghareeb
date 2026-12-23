-- OPTIONAL. Disposable local pilot only. This file is outside migrations/.
-- Apply in one transaction to API 3. Installing it does not enable messages.
do $guard$
begin
  if pg_catalog.to_regprocedure('public.gh_board()') is null
     or pg_catalog.to_regprocedure('public.gh_instance()') is null then
    raise exception 'gh_participation_required';
  end if;
  if (public.gh_instance() @> '{"app":"ghareeb","api":3}'::jsonb) is not true then
    raise exception 'gh_participation_required';
  end if;
end
$guard$;
create table gh_private.pilot_switch (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default false
);
insert into gh_private.pilot_switch default values;

-- One invitation doubles as the thread ID. Terminal states stay terminal, even
-- if the same pair later unblocks or attempts an invitation in reverse.
create table gh_private.invitations (
  id uuid primary key default gen_random_uuid(),
  initiator uuid not null references gh_private.members on delete cascade,
  recipient uuid not null references gh_private.members on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (initiator <> recipient)
);
create unique index one_pair on gh_private.invitations
  (least(initiator,recipient), greatest(initiator,recipient));
create index outgoing_invites on gh_private.invitations (initiator, created_at desc);
create index incoming_invites on gh_private.invitations (recipient, updated_at desc);
create table gh_private.messages (
  id uuid primary key default gen_random_uuid(),
  invitation_id uuid not null references gh_private.invitations on delete cascade,
  sender_id uuid not null references gh_private.members on delete cascade,
  body text not null check (char_length(body) between 1 and 1200),
  created_at timestamptz not null default clock_timestamp(),
  hidden_at timestamptz
);
create index messages_by_thread on gh_private.messages(invitation_id, created_at desc, id desc);
create index messages_by_sender on gh_private.messages(sender_id, created_at desc);
alter table gh_private.reports
  drop constraint one_report_target,
  add column message_id uuid references gh_private.messages on delete cascade,
  add constraint one_report_target check (num_nonnulls(post_id,answer_day,message_id) = 1),
  add unique (message_id, reporter_id);
alter table gh_private.pilot_switch enable row level security;
alter table gh_private.invitations enable row level security;
alter table gh_private.messages enable row level security;

-- Closing on the insert itself prevents a later unblock from restoring access.
create function gh_private.end_blocked_pair() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update gh_private.invitations
    set status = case when status = 'pending' then 'cancelled' else 'closed' end, updated_at = now()
    where status in ('pending','accepted')
      and least(initiator,recipient) = least(new.from_id,new.to_id)
      and greatest(initiator,recipient) = greatest(new.from_id,new.to_id);
  return null;
end;
$$;
create trigger end_blocked_pair after insert on gh_private.blocks
  for each row execute function gh_private.end_blocked_pair();

create function gh_private.end_ineligible_threads() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update gh_private.invitations
    set status = case when status = 'pending' then 'cancelled' else 'closed' end, updated_at = now()
    where new.id in (initiator,recipient)
      and ((status = 'pending' and not new.discoverable)
        or (status in ('pending','accepted') and new.suspended_at is not null));
  return null;
end;
$$;
create trigger end_ineligible_threads after update of discoverable,suspended_at on gh_private.members
  for each row when (not new.discoverable or new.suspended_at is not null)
  execute function gh_private.end_ineligible_threads();

create function gh_private.pilot_self() returns uuid
language plpgsql stable set search_path = '' as $$
declare
  member gh_private.members;
  binding bytea := gh_private.phone_binding();
begin
  select * into member from gh_private.members where account_id = auth.uid();
  if member.id is null then raise exception 'gh_forbidden'; end if;
  if member.suspended_at is not null then raise exception 'gh_suspended'; end if;
  if member.phone_binding <> binding then raise exception 'gh_phone'; end if;
  return member.id;
end;
$$;

-- The switch is administered by the owner via SQL, never by a client RPC.
-- Its row lock serializes an emergency pause with in-flight writes.
create function gh_private.require_pilot() returns void
language plpgsql set search_path = '' as $$
begin
  perform 1 from gh_private.pilot_switch where enabled for share;
  if not found then raise exception 'gh_chat_off'; end if;
end;
$$;

create view gh_private.open_threads with (security_invoker = true) as
  select i.* from gh_private.invitations i
    join gh_private.members a on a.id = i.initiator
    join gh_private.members b on b.id = i.recipient
   where a.suspended_at is null and b.suspended_at is null
     and gh_private.connected(a.id,b.id)
     and (i.status = 'accepted' or (i.status = 'pending' and a.discoverable and b.discoverable));

create function gh_private.inbox() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  who uuid := gh_private.pilot_self();
  entries jsonb;
  unavailable jsonb;
begin
  if not exists (select 1 from gh_private.pilot_switch where enabled) then
    return '{"enabled":false,"invitations":[],"unavailable":[]}'::jsonb;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', i.id, 'status', i.status, 'outgoing', i.initiator = who,
      'peer', gh_private.profile(case when i.initiator = who then i.recipient else i.initiator end)
    ) order by i.updated_at desc, i.id), '[]'::jsonb)
    into entries from gh_private.open_threads i where who in (i.initiator,i.recipient);
  -- Suppress the invite control on a current suggestion after the pair closed.
  -- Never send a list of previously blocked or withdrawn profiles.
  select coalesce(jsonb_agg(s->>'member_id'), '[]'::jsonb) into unavailable
    from jsonb_array_elements(gh_private.suggestions(who,(now() at time zone 'UTC')::date)) s
   where exists (select 1 from gh_private.invitations i
      where who in (i.initiator,i.recipient)
        and (s->>'member_id')::uuid in (i.initiator,i.recipient)
        and i.status in ('declined','cancelled','closed'));
  return jsonb_build_object('enabled',true,'invitations',entries,'unavailable',unavailable);
end;
$$;

create function gh_private.invite(p_member uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare who uuid := gh_private.pilot_self();
begin
  perform gh_private.require_pilot();
  if p_member is null or p_member = who then raise exception 'gh_forbidden'; end if;
  -- Take the pair in deterministic order before checking current eligibility.
  -- Consent withdrawal, suspension or blocking must serialize with creation.
  perform 1 from gh_private.members where id in (who,p_member) order by id for update;
  perform gh_private.actor();
  if not exists (select 1 from jsonb_array_elements(
       gh_private.suggestions(who,(now() at time zone 'UTC')::date)) s
       where s->>'member_id' = p_member::text) then raise exception 'gh_forbidden'; end if;
  if (select count(*) from gh_private.invitations
        where initiator = who and created_at > now() - interval '24 hours') >= 3
    then raise exception 'gh_limit'; end if;
  insert into gh_private.invitations(initiator,recipient) values (who,p_member)
    on conflict do nothing;
  if not found then raise exception 'gh_duplicate'; end if;
end;
$$;

create function gh_private.respond(p_invitation uuid, p_action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  item gh_private.invitations;
  next_status text;
begin
  if p_action = 'accept' then perform gh_private.require_pilot(); end if;
  select * into item from gh_private.invitations where id = p_invitation
    and who in (initiator,recipient) for update;
  if not found then raise exception 'gh_missing'; end if;
  if item.status = 'accepted' and p_action = 'accept' and who = item.recipient then return; end if;
  next_status := case
    when p_action = 'close' and item.status = 'accepted' then 'closed'
    when p_action = 'cancel' and item.status = 'pending' and who = item.initiator then 'cancelled'
    when p_action = 'decline' and item.status = 'pending' and who = item.recipient then 'declined'
    when p_action = 'accept' and item.status = 'pending' and who = item.recipient
      and exists (select 1 from gh_private.open_threads where id = item.id) then 'accepted'
    else null end;
  if next_status is null then raise exception 'gh_forbidden'; end if;
  update gh_private.invitations set status = next_status, updated_at = now() where id = item.id;
end;
$$;

create function gh_private.thread(p_invitation uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare who uuid := gh_private.pilot_self();
begin
  if not exists (select 1 from gh_private.pilot_switch where enabled) then raise exception 'gh_chat_off'; end if;
  if not exists (select 1 from gh_private.open_threads where id = p_invitation
      and status = 'accepted' and who in (initiator,recipient)) then raise exception 'gh_missing'; end if;
  return (select coalesce(jsonb_agg(to_jsonb(msg) order by created_at, id),'[]'::jsonb) from (
      select id, body, created_at, sender_id = who as mine from gh_private.messages
       where invitation_id = p_invitation and hidden_at is null
       order by created_at desc, id desc limit 100
    ) msg);
end;
$$;

create function gh_private.send(p_invitation uuid, p_body text) returns void
language plpgsql security definer set search_path = '' as $$
declare who uuid := gh_private.actor();
begin
  perform gh_private.require_pilot();
  perform 1 from gh_private.invitations where id = p_invitation
    and who in (initiator,recipient) and status = 'accepted' for update;
  if not found or not exists (select 1 from gh_private.open_threads where id = p_invitation) then
    raise exception 'gh_missing';
  end if;
  if (select count(*) from gh_private.messages where sender_id = who
         and created_at > clock_timestamp() - interval '10 minutes') >= 30 then raise exception 'gh_limit'; end if;
  insert into gh_private.messages(invitation_id,sender_id,body)
    values (p_invitation,who,gh_private.checked_text(p_body,1200));
  update gh_private.invitations set updated_at = now() where id = p_invitation;
end;
$$;

-- Previously received messages remain reportable by known ID after closure,
-- blocking or an emergency pause. Reporting cannot reopen or read a thread.
create function gh_private.report_message(p_message uuid, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  reason_text text := btrim(p_reason,E' \t\n\r');
begin
  if not exists (select 1 from gh_private.messages msg
      join gh_private.invitations i on i.id = msg.invitation_id
     where msg.id = p_message and who in (i.initiator,i.recipient) and msg.sender_id <> who
       and msg.hidden_at is null) then raise exception 'gh_missing'; end if;
  if reason_text is null or char_length(reason_text) not between 1 and 200 then raise exception 'gh_invalid'; end if;
  if (select count(*) from gh_private.reports where reporter_id = who
        and created_at > now() - interval '24 hours') >= 30 then raise exception 'gh_limit'; end if;
  insert into gh_private.reports(message_id, reporter_id, reason)
    values (p_message, who, reason_text) on conflict do nothing;
  if not found then raise exception 'gh_duplicate'; end if;
end;
$$;

-- Extend the existing queue without returning the thread, reporter, peer ID,
-- message ID or surrounding conversation, even to moderators.
create function gh_private.pilot_board() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  base jsonb := gh_private.board();
  who uuid := (base #>> '{me,id}')::uuid;
  queue jsonb;
begin
  if who is null then return base; end if;
  if (base->>'moderator')::boolean then
    select coalesce(jsonb_agg(item), '[]'::jsonb) into queue from (
      select item from (
        select item from jsonb_array_elements(base->'reports') item
         where not exists (select 1 from gh_private.reports r
                 where r.id=(item->>'id')::uuid and r.reporter_id=who)
        union all
        select jsonb_build_object('id',r.id,'author_name',m.name,'created_at',r.created_at,
                 'body','رسالة خاصة · ' || msg.body,'reason',r.reason)
          from gh_private.reports r
          join gh_private.messages msg on msg.id = r.message_id
          join gh_private.members m on m.id = msg.sender_id
         where r.resolved_at is null and m.id <> who and r.reporter_id <> who
      ) combined order by (item->>'created_at')::timestamptz, item->>'id' limit 50
    ) pending;
    base := base || jsonb_build_object('reports',queue);
  end if;
  return base || jsonb_build_object('pilot',exists(select 1 from gh_private.pilot_switch where enabled));
end;
$$;

create function gh_private.pilot_review(p_report uuid,p_action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid := gh_private.actor();
  msg gh_private.messages;
begin
  if not exists (select 1 from gh_private.moderators where member_id = who) then
    raise exception 'gh_forbidden';
  end if;
  if exists (select 1 from gh_private.reports where id=p_report and reporter_id=who)
    then raise exception 'gh_forbidden'; end if;
  select m.* into msg from gh_private.reports r join gh_private.messages m on m.id = r.message_id
   where r.id = p_report and r.resolved_at is null for update of r;
  if not found then
    perform gh_private.review(p_report,p_action);
    return;
  end if;
  if msg.sender_id = who then raise exception 'gh_forbidden'; end if;
  if p_action = 'hide' then
    update gh_private.messages set hidden_at = now() where id = msg.id;
  elsif p_action = 'suspend' then
    update gh_private.members set suspended_at = now() where id = msg.sender_id;
  elsif p_action is distinct from 'dismiss' then
    raise exception 'gh_invalid';
  end if;
  update gh_private.reports set resolved_at = now() where id = p_report;
  insert into gh_private.decisions(report_id, moderator_id, action)
    values (p_report, who, p_action);
end;
$$;

create or replace function public.gh_board() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.pilot_board();
$$;
create or replace function public.gh_review(p_report uuid, p_action text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.pilot_review(p_report,p_action);
$$;
create function public.gh_inbox() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.inbox();
$$;
create function public.gh_invite(p_member uuid) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.invite(p_member);
$$;
create function public.gh_respond(p_invitation uuid,p_action text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.respond(p_invitation,p_action);
$$;
create function public.gh_thread(p_invitation uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select gh_private.thread(p_invitation);
$$;
create function public.gh_send(p_invitation uuid,p_body text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.send(p_invitation,p_body);
$$;
create function public.gh_report_message(p_message uuid,p_reason text) returns void
language sql security invoker set search_path = '' as $$
  select gh_private.report_message(p_message,p_reason);
$$;
revoke all on all tables in schema gh_private from public, anon, authenticated;
revoke execute on all functions in schema gh_private from public, anon, authenticated;
grant execute on function gh_private.join_persona(date,int,text),
  gh_private.publish(text,text,text,uuid), gh_private.block_member(uuid,boolean),
  gh_private.report(uuid,text), gh_private.pilot_review(uuid,text),
  gh_private.pilot_board(), gh_private.answer_scenario(date,text,text),
  gh_private.discovery(boolean), gh_private.set_impact(text,text),
  gh_private.report_scenario(text,text), gh_private.inbox(), gh_private.invite(uuid),
  gh_private.respond(uuid,text), gh_private.thread(uuid), gh_private.send(uuid,text),
  gh_private.report_message(uuid,text) to authenticated;
revoke execute on function public.gh_board(), public.gh_review(uuid,text), public.gh_inbox(),
  public.gh_invite(uuid), public.gh_respond(uuid,text), public.gh_thread(uuid),
  public.gh_send(uuid,text), public.gh_report_message(uuid,text) from public, anon, authenticated;
grant execute on function public.gh_board(), public.gh_review(uuid,text), public.gh_inbox(),
  public.gh_invite(uuid), public.gh_respond(uuid,text), public.gh_thread(uuid),
  public.gh_send(uuid,text), public.gh_report_message(uuid,text) to authenticated;
