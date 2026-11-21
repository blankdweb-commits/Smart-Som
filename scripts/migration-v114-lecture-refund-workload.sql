-- ============================================================
-- v114 — LIVE LECTURE: REFUND RULE + WORKLOAD REDUCTION
--   (user directive, Nov 5 2026 — changes applied to shipped v112/v113)
-- PROJECT urhcvdcpxhxmmnavkcvd · re-run safe · service-role-only
--
-- 1. REFUND RULE (THE ONLY REFUND):
--      A refund exists exactly once per classroom, when the lecture does not
--      happen — cancelled by the owner, or never went live. It is ONE
--      admin-approved action that refunds EVERY paid seat of that lecture.
--      No refund for left / removed / blocked / missed-it / failed-recording.
--      Join-screen copy (exact, mandatory): "No refunds, unless the lecture
--      does not happen."
-- 2. PRESENCE WITHOUT TIMERS:
--      away_since replaces the heartbeat. Live listening comes from the
--      Cloudflare join/leave webhooks (RealtimeKit). Online/away status
--      renders from Supabase Realtime Presence; the DB stores ONLY
--      away_since. lecture_heartbeat is REMOVED.
-- 3. ONE SCHEDULED JOB (pg_cron, every minute): lecture_sweep() removes
--      seats away > away_limit_seconds and fails expired holds. Weekly:
--      listener rows roll into totals.
-- 4. CHAT loads in pages, minimal columns only.
-- 5. LISTENER totals: per-(note|session, user) rows roll up into totals.
-- ============================================================

-- ------------------------------------------------------------
-- 1. REFUND
-- ------------------------------------------------------------
alter table public.lecture_classrooms
  drop constraint if exists lecture_classrooms_status_check;
alter table public.lecture_classrooms
  add constraint lecture_classrooms_status_check
    check (status in ('active', 'cancelled', 'archived'));

alter table public.lecture_classrooms
  add column if not exists cancelled_at timestamptz;
alter table public.lecture_classrooms
  add column if not exists cancelled_reason text;

alter table public.lecture_seat_bundles
  add column if not exists refund_state text not null default 'none'
    check (refund_state in ('none', 'pending', 'refunded', 'failed')),
  add column if not exists refunded_at timestamptz,
  add column if not exists refund_error text;

create index if not exists idx_lecture_bundles_refund_state
  on public.lecture_seat_bundles (classroom_id) where refund_state in ('none', 'pending');
create index if not exists idx_lecture_classrooms_cancelled
  on public.lecture_classrooms (owner_id) where status = 'cancelled';

-- Owner cancels a lecture that has not happened (NOT A SINGLE session, live
-- or ended — one that ended means the lecture happened and no refund exists).
create or replace function public.lecture_classroom_cancel(
  p_owner uuid,
  p_classroom uuid,
  p_reason text default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_sessions integer;
  v_seats integer;
begin
  if p_owner is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_room from public.lecture_classrooms
   where id = p_classroom and owner_id = p_owner;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_' || upper(v_room.status));
  end if;

  select count(*) into v_sessions from public.lecture_sessions
   where classroom_id = p_classroom;
  if v_sessions > 0 then
    -- A session row exists: the lecture went live at least once, however
    -- briefly. The lecture happened; the refund gate stays closed forever.
    return jsonb_build_object('ok', false, 'error', 'REFUND_INELIGIBLE');
  end if;

  update public.lecture_classrooms
     set status = 'cancelled',
         cancelled_at = now(),
         cancelled_reason = btrim(coalesce(p_reason, '')),
         updated_at = now()
   where id = p_classroom;

  select coalesce(sum(seats_total), 0) into v_seats
    from public.lecture_seat_bundles where classroom_id = p_classroom;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (p_classroom, p_owner, 'lecture_classroom_cancelled', null,
      jsonb_build_object('reason', btrim(coalesce(p_reason, '')), 'paidSeats', v_seats));

  return jsonb_build_object('ok', true, 'refundEligible', v_seats > 0, 'paidSeats', v_seats);
end;
$$;

revoke all on function public.lecture_classroom_cancel(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_cancel(uuid, uuid, text) to service_role;

-- REFUND — step 1 (BEGIN). ONE admin-approved action per lecture. Flags every
-- paid seat bundle (one bundle = one Paystack charge) refund-pending and
-- returns the charge list for the payment caller. Paystack itself is called
-- by the Vercel payment files (the DB can never hold a provider secret).
create or replace function public.admin_lecture_refund_begin(
  p_actor uuid,
  p_classroom uuid
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_is_admin boolean;
  v_room public.lecture_classrooms;
  v_sessions integer;
  v_list jsonb;
begin
  select exists (select 1 from public.profiles
                  where id = coalesce(p_actor, '00000000-0000-0000-0000-000000000000'::uuid)
                    and role in ('admin', 'super_admin')) into v_is_admin;
  if not v_is_admin then
    return jsonb_build_object('ok', false, 'error', 'NOT_ADMIN');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;

  -- Eligible = cancelled, OR never went live and still active.
  if v_room.status <> 'cancelled' then
    select count(*) into v_sessions from public.lecture_sessions
     where classroom_id = p_classroom;
    if v_sessions > 0 then
      return jsonb_build_object('ok', false, 'error', 'REFUND_INELIGIBLE');
    end if;
  end if;

  -- Idempotent: a second begin returns the SAME pending list, never double-flags.
  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
  select p_classroom, p_actor, 'lecture_refund_begin', null,
         jsonb_build_object('bundles', count(*), 'seats', coalesce(sum(b.seats_total), 0))
    from public.lecture_seat_bundles b
   where b.classroom_id = p_classroom
     and b.refund_state = 'none'
     and b.seats_total > 0
   having count(*) > 0;

  update public.lecture_seat_bundles
     set refund_state = 'pending'
   where classroom_id = p_classroom
     and refund_state = 'none'
     and seats_total > 0;

  select coalesce(jsonb_agg(jsonb_build_object(
      'reference', b.reference, 'buyerId', b.buyer_id,
      'seatsTotal', b.seats_total,
      'amountKobo', b.seats_total * coalesce((public._lecture_cfg() ->> 'seat_price_kobo')::int, 30000))
    ), '[]'::jsonb)
    into v_list
  from public.lecture_seat_bundles b
   where b.classroom_id = p_classroom and b.refund_state = 'pending';

  return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'charges', v_list);
end;
$$;

revoke all on function public.admin_lecture_refund_begin(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.admin_lecture_refund_begin(uuid, uuid) to service_role;

-- REFUND — step 2 (SETTLE), one call per charge. Marks refunded / failed with
-- the provider error. `p_transfer_succeeded` is meaningless here: a Paystack
-- refund either succeeds (refunded) or fails to INITIATE (failed, retryable).
create or replace function public.admin_lecture_refund_settle(
  p_actor uuid,
  p_reference text,
  p_ok boolean,
  p_error text default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_b public.lecture_seat_bundles;
  v_is_admin0 boolean;
begin
  select exists (select 1 from public.profiles
                  where id = coalesce(p_actor, '00000000-0000-0000-0000-000000000000'::uuid)
                    and role in ('admin', 'super_admin')) into v_is_admin0;
  if not coalesce(v_is_admin0, false) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ADMIN');
  end if;

  select * into v_b from public.lecture_seat_bundles
   where reference = btrim(coalesce(p_reference, ''));
  if v_b.id is null then
    return jsonb_build_object('ok', false, 'error', 'BUNDLE_NOT_FOUND');
  end if;
  if v_b.refund_state not in ('pending', 'failed') then
    return jsonb_build_object('ok', true, 'replay', true, 'refundState', v_b.refund_state);
  end if;

  update public.lecture_seat_bundles
     set refund_state = case when coalesce(p_ok, false) then 'refunded' else 'failed' end,
         refunded_at = case when coalesce(p_ok, false) then now() else null end,
         refund_error = coalesce(btrim(coalesce(p_error, '')), null)
   where id = v_b.id;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (v_b.classroom_id, p_actor,
      case when coalesce(p_ok, false) then 'lecture_refund_ok' else 'lecture_refund_failed' end,
      null, jsonb_build_object('reference', v_b.reference, 'error', p_error));

  return jsonb_build_object('ok', true, 'refundState',
    case when coalesce(p_ok, false) then 'refunded' else 'failed' end);
end;
$$;

revoke all on function public.admin_lecture_refund_settle(uuid, text, boolean, text)
  from public, anon, authenticated;
grant execute on function public.admin_lecture_refund_settle(uuid, text, boolean, text) to service_role;

-- ------------------------------------------------------------
-- 2. PRESENCE — away_since replaces the heartbeat.
-- ------------------------------------------------------------
alter table public.lecture_classroom_members
  add column if not exists away_since timestamptz default now();
create index if not exists idx_lecture_members_away
  on public.lecture_classroom_members (status, away_since);
create index if not exists idx_lecture_members_heartbeat
  on public.lecture_classroom_members (status, last_heartbeat_at);

-- Webhook model: Cloudflare join/leave (RealtimeKit) hit ONE Edge endpoint
-- which calls this ONCE per transition. p_online = false stamps away_since;
-- p_online = true clears it. Nothing else in the DB tracks presence.
create or replace function public.lecture_presence_set(
  p_user uuid,
  p_classroom uuid,
  p_online boolean
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if p_user is null or p_classroom is null or p_online is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  update public.lecture_classroom_members
     set away_since = case when p_online then null else now() end,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_user
     and role = 'member'
     and status = 'active';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIVE_MEMBER');
  end if;
  return jsonb_build_object('ok', true, 'awaySince', case when p_online then null else now() end);
end;
$$;

revoke all on function public.lecture_presence_set(uuid, uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.lecture_presence_set(uuid, uuid, boolean) to service_role;

-- The heartbeat RPC is REMOVED (was the per-student timer it is meant to kill).
drop function if exists public.lecture_heartbeat(uuid, uuid);

-- Owner status management: restore stamps a fresh away window.
create or replace function public.lecture_classroom_set_member(
  p_owner uuid,
  p_classroom uuid,
  p_member uuid,
  p_action text              -- 'remove' | 'restore' | 'block'
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_new_status text;
  v_seat text;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  if p_member = p_owner then
    return jsonb_build_object('ok', false, 'error', 'OWNER_TARGET');
  end if;

  v_new_status := case p_action
    when 'remove' then 'removed'
    when 'block' then 'blocked'
    when 'restore' then 'active'
    else null end;

  if v_new_status is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_ACTION');
  end if;

  select seat_reference into v_seat
    from public.lecture_classroom_members
   where classroom_id = p_classroom and user_id = p_member and role = 'member';

  update public.lecture_classroom_members
     set status = v_new_status,
         blocked_reason = case v_new_status when 'blocked' then p_action else null end,
         away_since = case p_action when 'restore' then now() else away_since end,
         last_heartbeat_at = case p_action when 'restore' then now() else last_heartbeat_at end,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_member
     and role = 'member';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if p_action = 'block' then
    perform public._lecture_free_seat(p_classroom, v_seat);
  end if;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_member_' || p_action, p_member);

  return jsonb_build_object('ok', true, 'status', v_new_status);
end;
$$;

revoke all on function public.lecture_classroom_set_member(uuid, uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_set_member(uuid, uuid, uuid, text) to service_role;

-- Join live = presence arrived the honest way (the webhook may lag); the row
-- is present again.
create or replace function public.lecture_join_live(p_user uuid, p_classroom uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_member public.lecture_classroom_members;
  v_profile public.lecture_profiles;
  v_session uuid;
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_member
    from public.lecture_classroom_members
   where classroom_id = p_classroom
     and user_id = p_user;

  if v_member.user_id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if v_member.role <> 'owner' and v_member.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'NO_REENTRY');
  end if;
  if v_member.role <> 'owner' and v_member.status = 'removed' then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  select * into v_profile from public.lecture_profiles
   where user_id = p_user;

  if v_profile.user_id is null then
    return jsonb_build_object('ok', false, 'error', 'PROFILE_REQUIRED');
  end if;
  if not v_profile.photo_ready then
    return jsonb_build_object('ok', false, 'error', 'PHOTO_REQUIRED');
  end if;

  select id into v_session from public._lecture_live_session(p_classroom);
  if v_session is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  update public.lecture_classroom_members
     set away_since = null, last_heartbeat_at = now(), status = 'active', updated_at = now()
   where classroom_id = p_classroom and user_id = p_user;

  insert into public.lecture_stage_slots (session_id, user_id)
    values (v_session, p_user)
  on conflict (session_id, user_id) do update set updated_at = now();

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_user, 'lecture_joined_live', p_user);

  return jsonb_build_object('ok', true, 'sessionId', v_session, 'role', v_member.role);
end;
$$;

revoke all on function public.lecture_join_live(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_join_live(uuid, uuid) to service_role;

-- THE SWEEP, re-chained: runs every minute from pg_cron (never from any
-- per-student call). Away removal ONLY while the classroom is live — a
-- member who claims before the lecturer starts owes nothing yet. Away means
-- the presence model says so (away_since), nothing else.
create or replace function public.lecture_sweep()
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_away integer := coalesce((public._lecture_cfg() ->> 'away_limit_seconds')::int, 600);
  v_count integer;
  v_gone integer;
begin
  -- Expired holds are failed so the cap races can never resurrect them.
  update public.lecture_seat_orders
     set status = 'failed'
   where status = 'held' and hold_expires_at <= now();
  get diagnostics v_count = row_count;

  with gone as (
    update public.lecture_classroom_members m
       set status = 'blocked',
           blocked_reason = 'away_expired',
           updated_at = now()
     where m.role = 'member'
       and m.status = 'active'
       and m.away_since is not null
       and m.away_since < now() - make_interval(secs => v_away)
       and m.classroom_id in (select id from public.lecture_classrooms where status = 'active')
       and exists (select 1 from public.lecture_sessions s
                    where s.classroom_id = m.classroom_id and s.status = 'live')
    returning m.classroom_id, m.user_id, m.seat_reference
  ), freed as (
    update public.lecture_classroom_invites i
       set max_uses = i.max_uses + 1
      from gone g
      join public.lecture_seat_bundles b on b.reference = g.seat_reference
        and b.classroom_id = g.classroom_id
     where i.bundle_id = b.id
       and i.kind = 'bundle_link'
       and btrim(g.seat_reference) <> ''
       and (i.max_uses is null or i.max_uses < 200)
  ), audited as (
    insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    select classroom_id, null, 'lecture_away_removed', user_id,
           jsonb_build_object('awayLimitSeconds', v_away)
      from gone
  )
  select count(*)::integer into v_gone
    from gone;

  return jsonb_build_object('ok', true, 'holds_failed', v_count,
    'away_removed', v_gone);
end;
$$;

revoke all on function public.lecture_sweep() from public, anon, authenticated;
grant execute on function public.lecture_sweep() to service_role;

-- ------------------------------------------------------------
-- 3. CHAT PAGE — paginated, ONLY the columns a screen needs. One DB call
--    per screenful, never per message.
-- ------------------------------------------------------------
create or replace function public.lecture_chat_page(
  p_user uuid,
  p_classroom uuid,
  p_session uuid default null,
  p_before bigint default null,
  p_limit integer default 40
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_member public.lecture_classroom_members;
  v_session uuid;
  v_page jsonb;
  v_more boolean;
  v_lim int := greatest(least(coalesce(p_limit, 40), 60), 10);
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_member from public.lecture_classroom_members
   where classroom_id = p_classroom and user_id = p_user;
  if v_member.user_id is null
     or (v_member.role <> 'owner' and v_member.status <> 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if p_session is not null then
    select id into v_session from public.lecture_sessions
     where id = p_session and classroom_id = p_classroom;
    if v_session is null then
      return jsonb_build_object('ok', false, 'error', 'SESSION_NOT_FOUND');
    end if;
  else
    select id into v_session from public._lecture_live_session(p_classroom);
  end if;

  select coalesce(jsonb_agg(j) filter (where rn <= v_lim), '[]'::jsonb),
         coalesce(max(rn) > v_lim, false)
    into v_page, v_more
  from (
    select row_number() over (order by m.id desc) as rn,
           jsonb_build_object(
        'id', m.id,
        'kind', m.kind,
        'text', m.text,
        'authorId', m.author_id,
        'authorName', coalesce(p.display_name, 'Scholar'),
        'offsetSeconds', m.offset_seconds,
        'createdAt', m.created_at
      ) as j
      from public.lecture_messages m
      left join public.lecture_profiles p on p.user_id = m.author_id
     where m.classroom_id = p_classroom
       and (v_member.role = 'owner' or m.session_id = v_session)
       and (p_before is null or m.id < p_before)
  ) t;

  return jsonb_build_object('ok', true, 'sessionId', v_session, 'messages', v_page,
    'hasMore', v_more);
end;
$$;

revoke all on function public.lecture_chat_page(uuid, uuid, uuid, bigint, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_chat_page(uuid, uuid, uuid, bigint, integer) to service_role;

-- ------------------------------------------------------------
-- 4. LISTENER TOTALS — tick rows roll into totals a few weeks after the
--    lecture, then the rows go. Rollback restores the structure and the
--    totals (the merged raw rows are gone forever — that is the archive).
-- ------------------------------------------------------------
alter table public.lecture_notes
  add column if not exists listen_seconds_total integer not null default 0,
  add column if not exists listener_count_total integer not null default 0;
alter table public.lecture_sessions
  add column if not exists listen_seconds_total integer not null default 0,
  add column if not exists listener_count_total integer not null default 0;
alter table public.note_listens add column if not exists rolled_up boolean not null default false;
alter table public.session_listens add column if not exists rolled_up boolean not null default false;

create index if not exists idx_note_listens_rollup
  on public.note_listens (rolled_up, updated_at);
create index if not exists idx_session_listens_rollup
  on public.session_listens (rolled_up, updated_at);

create or replace function public.lecture_listeners_rollup(p_older_than_days integer default 14)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_days int := greatest(coalesce(p_older_than_days, 14), 1);
  v_note_rows integer;
  v_session_rows integer;
  v_deleted integer;
begin
  -- MERGE the aged per-user rows into the totals, THEN flag them rolled_up.
  -- Nothing is deleted before the totals carry the seconds.
  with aged as (
    select note_id, sum(seconds) as s, count(*) as c
      from public.note_listens
     where rolled_up = false
       and updated_at < now() - make_interval(days => v_days)
     group by note_id
  ), merged as (
    update public.lecture_notes n
       set listen_seconds_total = n.listen_seconds_total + aged.s,
           listener_count_total = n.listener_count_total + aged.c,
           updated_at = now()
      from aged
     where n.id = aged.note_id
    returning 1
  )
  select count(*) into v_note_rows from merged;

  update public.note_listens
     set rolled_up = true
   where rolled_up = false
     and updated_at < now() - make_interval(days => v_days);
  get diagnostics v_deleted = row_count;

  with aged as (
    select session_id, sum(seconds) as s, count(*) as c
      from public.session_listens
     where rolled_up = false
       and updated_at < now() - make_interval(days => v_days)
     group by session_id
  ), merged as (
    update public.lecture_sessions s
       set listen_seconds_total = s.listen_seconds_total + aged.s,
           listener_count_total = s.listener_count_total + aged.c
      from aged
     where s.id = aged.session_id
    returning 1
  )
  select count(*) into v_session_rows from merged;

  delete from public.note_listens
   where rolled_up = true and updated_at < now() - make_interval(days => v_days);
  delete from public.session_listens
   where rolled_up = true and updated_at < now() - make_interval(days => v_days);

  return jsonb_build_object('ok', true, 'note_rows_merged', v_note_rows,
    'session_rows_merged', v_session_rows);
end;
$$;

revoke all on function public.lecture_listeners_rollup(integer)
  from public, anon, authenticated;
grant execute on function public.lecture_listeners_rollup(integer) to service_role;

-- ------------------------------------------------------------
-- 5. pg_cron — the ONE scheduled job per minute + the weekly rollup.
--    If the extension is not installable here, both jobs must be scheduled
--    from the Supabase Dashboard (Database → Extensions → pg_cron) and the
--    calls above run verbatim in the SQL Editor cron jobs list.
-- ------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    execute 'create extension if not exists pg_cron';
    begin
      perform cron.unschedule('lecture-sweep-every-minute');
    exception when others then null;
    end;
    perform cron.schedule('lecture-sweep-every-minute', '* * * * *',
      'select public.lecture_sweep()');
    begin
      perform cron.unschedule('lecture-listeners-rollup-weekly');
    exception when others then null;
    end;
    perform cron.schedule('lecture-listeners-rollup-weekly', '0 4 * * 1',
      'select public.lecture_listeners_rollup(14)');
    raise notice 'pg_cron jobs scheduled';
  else
    raise notice 'pg_cron NOT AVAILABLE — schedule both jobs from the dashboard; nothing changed';
  end if;
end;
$$;

notify pgrst, 'reload schema';

-- ============================================================
-- DONE. Re-run safe. Join-screen copy (exact): "No refunds, unless the
-- lecture does not happen."
-- ============================================================
