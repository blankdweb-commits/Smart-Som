-- ============================================================
-- migration-v112-live-classes-foundation.sql
--
-- LIVE CLASSES — classroom foundation (PolyNurse Live Lecture).
--
--   * lecture_classrooms            the room (owner, subject, price, window)
--   * lecture_classroom_members     owner/member seats (status active|removed)
--   * lecture_seat_bundles          a paid Paystack bundle of N seats
--   * lecture_classroom_invites     join codes (kind 'bundle_link'|'open')
--   * lecturer_permissions          admin-granted lecturer status
--   * server_config('live_classes') one authoritative jsonb config row
--
-- Access model: every table is RLS-ON with ZERO client policies and every
-- default client grant is explicitly revoked — the API's service role is the
-- only path, exactly like wallet_pins (v110) and the blitz bank (v101).
-- Membership / seat claims run through SECURITY DEFINER RPCs that take the
-- actor's uuid as a parameter; the API only ever passes the uuid it resolved
-- from the verified bearer token, never anything the client typed.
--
-- Money inside the grant path never touches student coins: seat bundles are
-- naira purchases and are granted ONLY by api/verify-payment.js /
-- api/payments-webhook.js via lecture_classroom_grant_bundle, which is
-- reference-idempotent (same reference always returns the SAME code and counts
-- one bundle once, mirroring community_anonymous_create_gifts in v57).
--
-- Config values merge (existing keys win) so operator tweaks survive re-runs.
--
-- Idempotent and forward-only. Same single signatures everywhere (no PGRST203
-- overload traps). Owner management functions take p_owner explicitly and
-- re-verify that the caller owns the classroom inside the definer body.
--
-- Apply: node scripts/run-migration.mjs scripts/migration-v112-live-classes-foundation.sql
-- ============================================================

-- ------------------------------------------------------------
-- 1. CENTRAL CONFIG — one authoritative jsonb row (v46 pattern).
--    Merged key-by-key on conflict so operator edits survive.
-- ------------------------------------------------------------
insert into public.server_config (key, value, description)
values (
  'live_classes',
  '{
     "seat_price_kobo": 30000,
     "max_seats_per_bundle": 50,
     "replay_window_days": 7,
     "max_replay_window_days": 90,
     "invite_max_uses": 200
   }'::jsonb,
  'Live Classes rules: default seat price (kobo), bundle size cap, replay window days and bounds'
)
on conflict (key) do update
  set value = server_config.value || excluded.value,
      description = excluded.description;


-- ------------------------------------------------------------
-- 2. TABLES
-- ------------------------------------------------------------

-- 2a. Classrooms
create table if not exists public.lecture_classrooms (
  id                  uuid primary key default gen_random_uuid(),
  owner_id            uuid not null references auth.users (id) on delete cascade,
  title               text not null check (char_length(trim(title)) between 3 and 120),
  subject             text check (subject is null or char_length(trim(subject)) <= 120),
  description         text check (description is null or char_length(trim(description)) <= 800),
  cover_url           text,
  status              text not null default 'active' check (status in ('active', 'archived')),
  ticket_price_kobo   integer not null default 30000
                        check (ticket_price_kobo between 0 and 5000000),
  replay_window_days  smallint not null default 7 check (replay_window_days between 1 and 90),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

-- 2b. Member seats. unique(classroom, user) so a removed member can be
-- RESTORED by flipping status back to active without losing history.
create table if not exists public.lecture_classroom_members (
  id             uuid primary key default gen_random_uuid(),
  classroom_id   uuid not null references public.lecture_classrooms (id) on delete cascade,
  user_id        uuid not null references auth.users (id) on delete cascade,
  role           text not null default 'member' check (role in ('owner', 'member')),
  status         text not null default 'active' check (status in ('active', 'removed')),
  seat_reference text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint lecture_classroom_members_unique
    unique (classroom_id, user_id)
);

-- 2c. Paid seat bundles. The payment reference identifies one Paystack order;
--     grants are idempotent on it.
create table if not exists public.lecture_seat_bundles (
  id           uuid primary key default gen_random_uuid(),
  classroom_id uuid not null references public.lecture_classrooms (id) on delete cascade,
  buyer_id     uuid not null references auth.users (id) on delete cascade,
  seats_total  integer not null check (seats_total between 1 and 50),
  reference    text not null unique,
  created_at   timestamptz not null default now()
);

-- 2d. Join codes. A 'bundle_link' code is minted once per bundle for its N
--     seats; an 'open' code is minted by the owner for direct joins.
create table if not exists public.lecture_classroom_invites (
  id           uuid primary key default gen_random_uuid(),
  classroom_id uuid not null references public.lecture_classrooms (id) on delete cascade,
  kind         text not null check (kind in ('bundle_link', 'open')),
  code         text not null unique,
  max_uses     integer check (max_uses is null or max_uses between 1 and 50),
  used_count   integer not null default 0 check (used_count >= 0),
  revoked      boolean not null default false,
  expires_at   timestamptz,
  created_by   uuid not null references auth.users (id) on delete cascade,
  bundle_id    uuid references public.lecture_seat_bundles (id) on delete set null,
  created_at   timestamptz not null default now(),
  constraint lecture_invites_used_within_max
    check (max_uses is null or used_count <= max_uses)
);

-- 2e. Admin-granted lecturer status (mirror of flashcard_access entitlements;
--     profiles.role stays student/admin/super_admin).
create table if not exists public.lecturer_permissions (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  granted_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  revoked_at timestamptz
);

-- ------------------------------------------------------------
-- 3. RLS / ACL — RLS on, no policies, all client grants revoked.
--    The service role bypasses RLS; the API is the only door.
-- ------------------------------------------------------------
alter table public.lecture_classrooms         enable row level security;
alter table public.lecture_classroom_members  enable row level security;
alter table public.lecture_seat_bundles       enable row level security;
alter table public.lecture_classroom_invites  enable row level security;
alter table public.lecturer_permissions       enable row level security;

revoke all on public.lecture_classrooms        from public, anon, authenticated;
revoke all on public.lecture_classroom_members from public, anon, authenticated;
revoke all on public.lecture_seat_bundles      from public, anon, authenticated;
revoke all on public.lecture_classroom_invites from public, anon, authenticated;
revoke all on public.lecturer_permissions      from public, anon, authenticated;

create index if not exists idx_lecture_classrooms_owner
  on public.lecture_classrooms (owner_id, status);
create index if not exists idx_lecture_members_classroom
  on public.lecture_classroom_members (classroom_id);
create index if not exists idx_lecture_members_user
  on public.lecture_classroom_members (user_id);
create index if not exists idx_lecture_invites_classroom
  on public.lecture_classroom_invites (classroom_id);
create index if not exists idx_lecture_bundles_classroom
  on public.lecture_seat_bundles (classroom_id);

comment on table public.lecture_classrooms is
  'Live Classes classroom. Owner = admin-granted lecturer. No client policies; reads/writes go through /api/community/lecture/* with the service role.';
comment on table public.lecture_classroom_members is
  'Live Classes membership. status=removed preserves history (RESTOREable). unique(classroom,user).';
comment on table public.lecture_classroom_invites is
  'Live Classes join codes. bundle_link = minted per paid seat bundle; open = owner-created. Service model like anonymous gift codes (v57).';
comment on table public.lecturer_permissions is
  'Admin-granted lecturer status. Kept separate from profiles.role; never trusted from the client.';


-- ------------------------------------------------------------
-- 4. SHARED HELPERS
--    8-char codes from [A-HJ-NP-Z2-9] — no 0/O/I/L/1 (v57 charset, plus 1).
-- ------------------------------------------------------------
create or replace function public._lecture_invite_code()
returns text
language plpgsql
set search_path = public
as $$
declare
  v_pool text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text;
  v_i    int;
  v_try  int;
begin
  for v_try in 1 .. 5 loop
    v_code := '';
    for v_i in 1 .. 8 loop
      v_code := v_code || substr(v_pool, 1 + floor(random() * char_length(v_pool))::int, 1);
    end loop;
    if not exists (
      select 1 from public.lecture_classroom_invites where code = v_code
    ) then
      return v_code;
    end if;
  end loop;
  raise exception 'LECTURE_INVITE_CODE_EXHAUSTED';
end;
$$;

revoke all on function public._lecture_invite_code() from public, anon, authenticated;
grant execute on function public._lecture_invite_code() to service_role;


-- ------------------------------------------------------------
-- 5. ADMIN GRANT — mirror of admin_set_flashcard_access (v11).
--    Granted to authenticated; the admin console calls it from the browser.
-- ------------------------------------------------------------
create or replace function public.admin_grant_lecturer(
  p_user_id uuid,
  p_granted boolean
)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_target_role public.profiles.role%type;
begin
  if not public.is_admin() then
    raise exception 'Not authorized: admin role required';
  end if;

  select role into v_target_role
    from public.profiles
    where id = p_user_id;
  if not found then
    raise exception 'User not found';
  end if;

  if v_target_role = 'super_admin' then
    raise exception 'Cannot modify a super admin';
  end if;

  insert into public.lecturer_permissions (user_id, granted_by)
    values (p_user_id, auth.uid())
  on conflict (user_id) do update
    set granted_by = case when coalesce(p_granted, false) then auth.uid()
                          else lecturer_permissions.granted_by end,
        revoked_at = case when not coalesce(p_granted, false) then now()
                          else null end;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (
    p_user_id,
    auth.uid(),
    case when coalesce(p_granted, false) then 'lecturer_grant' else 'lecturer_revoke' end,
    jsonb_build_object('admin_id', auth.uid(), 'granted', coalesce(p_granted, false))
  );
end;
$$;

revoke all on function public.admin_grant_lecturer(uuid, boolean) from public, anon, authenticated;
grant execute on function public.admin_grant_lecturer(uuid, boolean) to authenticated;


-- ------------------------------------------------------------
-- 6. CLASSROOM CREATE — the API passes the VERIFIED caller uuid.
--    Refuses anyone without an ACTIVE lecturer permission. Resolves the
--    default price / window bounds from server_config('live_classes').
-- ------------------------------------------------------------
create or replace function public.lecture_classroom_create(
  p_owner             uuid,
  p_title             text,
  p_subject           text default null,
  p_description       text default null,
  p_ticket_price_kobo integer default null,
  p_replay_window_days smallint default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_cfg      jsonb;
  v_title    text;
  v_subject  text;
  v_desc     text;
  v_price    integer;
  v_window   smallint;
  v_room_id  uuid;
begin
  if p_owner is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if not exists (
    select 1 from public.lecturer_permissions
     where user_id = p_owner and revoked_at is null
  ) then
    return jsonb_build_object('ok', false, 'error', 'LECTURER_PERMISSION_REQUIRED');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);

  v_title := btrim(coalesce(p_title, ''));
  if char_length(v_title) < 3 or char_length(v_title) > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TITLE');
  end if;

  v_subject := nullif(btrim(coalesce(p_subject, '')), '');
  if v_subject is not null and char_length(v_subject) > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SUBJECT');
  end if;

  v_desc := nullif(btrim(coalesce(p_description, '')), '');
  if v_desc is not null and char_length(v_desc) > 800 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_DESCRIPTION');
  end if;

  v_price := coalesce(p_ticket_price_kobo,
              coalesce((v_cfg->>'seat_price_kobo')::int, 30000));
  if v_price < 0 or v_price > 5000000 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PRICE');
  end if;

  v_window := coalesce(p_replay_window_days,
               coalesce((v_cfg->>'replay_window_days')::smallint, 7));
  if v_window < 1 or v_window > coalesce((v_cfg->>'max_replay_window_days')::int, 90) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW');
  end if;

  insert into public.lecture_classrooms
    (owner_id, title, subject, description, ticket_price_kobo, replay_window_days)
  values (p_owner, v_title, v_subject, v_desc, v_price, v_window)
  returning id into v_room_id;

  insert into public.lecture_classroom_members (classroom_id, user_id, role, status)
    values (v_room_id, p_owner, 'owner', 'active');

  return jsonb_build_object('ok', true, 'classroomId', v_room_id);
end;
$$;

revoke all on function public.lecture_classroom_create(uuid, text, text, text, integer, smallint)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_create(uuid, text, text, text, integer, smallint)
  to service_role;


-- ------------------------------------------------------------
-- 7. CLAIM A JOIN CODE — atomic, advisory-locked per code. Mirrors the v57
--    gift-redemption contract: refusals never consume the code, replay safe.
-- ------------------------------------------------------------
create or replace function public.claim_lecture_invite(
  p_user uuid,
  p_code text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_code      text := btrim(coalesce(p_code, ''));
  v_invite    public.lecture_classroom_invites;
  v_room      public.lecture_classrooms;
  v_seat_ref  text;
begin
  if p_user is null or v_code = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  v_code := upper(v_code);

  perform pg_advisory_xact_lock(hashtext('lecture_invite:' || v_code));

  select * into v_invite
    from public.lecture_classroom_invites
   where code = v_code
     for update;

  if v_invite.id is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  if v_invite.revoked then
    return jsonb_build_object('ok', false, 'error', 'INVITE_REVOKED');
  end if;

  if v_invite.expires_at is not null and v_invite.expires_at <= now() then
    return jsonb_build_object('ok', false, 'error', 'INVITE_EXPIRED');
  end if;

  if v_invite.max_uses is not null and v_invite.used_count >= v_invite.max_uses then
    return jsonb_build_object('ok', false, 'error', 'NO_SEATS_LEFT');
  end if;

  select * into v_room
    from public.lecture_classrooms
   where id = v_invite.classroom_id;

  if v_room.id is null or v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_UNAVAILABLE');
  end if;

  if exists (
    select 1 from public.lecture_classroom_members
     where classroom_id = v_room.id and user_id = p_user and status = 'active'
  ) then
    return jsonb_build_object(
      'ok', true, 'classroomId', v_room.id, 'title', v_room.title,
      'alreadyMember', true
    );
  end if;

  -- A code minted for one paid bundle is provenance: record the code, and for
  -- bundle seats also mark the claiming with the bundle reference.
  v_seat_ref := v_code;
  if v_invite.bundle_id is not null then
    select reference into v_seat_ref
      from public.lecture_seat_bundles
     where id = v_invite.bundle_id;
  end if;

  insert into public.lecture_classroom_members
    (classroom_id, user_id, role, status, seat_reference)
  values
    (v_room.id, p_user, 'member', 'active', v_seat_ref)
  on conflict (classroom_id, user_id) do update
    set status = 'active',
        seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
        updated_at = now();

  update public.lecture_classroom_invites
     set used_count = used_count + 1
   where id = v_invite.id;

  return jsonb_build_object(
    'ok', true, 'classroomId', v_room.id, 'title', v_room.title,
    'alreadyMember', false
  );
end;
$$;

revoke all on function public.claim_lecture_invite(uuid, text) from public, anon, authenticated;
grant execute on function public.claim_lecture_invite(uuid, text) to service_role;


-- ------------------------------------------------------------
-- 8. BUNDLE GRANT — called ONLY by api/verify-payment.js and
--    api/payments-webhook.js after the Paystack amount is proven.
-- ------------------------------------------------------------
create or replace function public.lecture_classroom_grant_bundle(
  p_reference text,
  p_classroom uuid,
  p_buyer uuid,
  p_seats integer,
  p_for_me boolean default true
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_ref      text := btrim(coalesce(p_reference, ''));
  v_existing public.lecture_seat_bundles;
  v_room     public.lecture_classrooms;
  v_seats    int;
  v_for_me   boolean;
  v_shareable int;
  v_bundle   uuid;
  v_code     text;
begin
  if v_ref = '' or p_classroom is null or p_buyer is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  if coalesce(p_seats, 0) < 1 or p_seats > 50 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SEAT_COUNT');
  end if;

  v_for_me := coalesce(p_for_me, true);
  v_seats := p_seats;
  v_shareable := v_seats - (case when v_for_me then 1 else 0 end);

  select * into v_existing
    from public.lecture_seat_bundles
   where reference = v_ref;

  if v_existing.id is not null then
    -- Idempotent replay: return the SAME bundle and its SAME join code (null
    -- when every seat in the bundle was the buyer's own).
    select code into v_code
      from public.lecture_classroom_invites
     where bundle_id = v_existing.id
       and kind = 'bundle_link'
     order by created_at
     limit 1;

    -- Restore the buyer's own seat on a replay where the first pass crashed
    -- between the bundle insert and the for_me grant.
    if v_for_me then
      insert into public.lecture_classroom_members
        (classroom_id, user_id, role, status, seat_reference)
      values (v_existing.classroom_id, p_buyer, 'member', 'active', v_ref)
      on conflict (classroom_id, user_id) do update
        set status = 'active',
            seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
            updated_at = now();
    end if;

    return jsonb_build_object(
      'ok', true, 'code', v_code, 'bundleId', v_existing.id, 'grantedForMe', v_for_me
    );
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;
  -- Deliberately NO status check here: the PAYMENT IS CAPTURED by the time the
  -- payment files call this, so the bundle must always land (a claim through
  -- the code still refuses an archived room at CLAIM time; restoring 'active'
  -- re-opens the door). Refusing a grant after capture would be a refund
  -- disguised as a permission decision — the anonymous bundle path later
  -- refuses GROUP_NOT_ACTIVE, but for a LIVE classroom the archive is
  -- reversible and the money is already taken.

  perform pg_advisory_xact_lock(hashtext('lecture_bundle:' || v_ref));

  -- Re-check under the lock (verify + webhook racing on one payment).
  select * into v_existing
    from public.lecture_seat_bundles
   where reference = v_ref;

  if v_existing.id is not null then
    select code into v_code
      from public.lecture_classroom_invites
     where bundle_id = v_existing.id and kind = 'bundle_link'
     order by created_at limit 1;
    if v_for_me then
      insert into public.lecture_classroom_members
        (classroom_id, user_id, role, status, seat_reference)
        values (v_existing.classroom_id, p_buyer, 'member', 'active', v_ref)
        on conflict (classroom_id, user_id) do update
          set status = 'active',
              seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
              updated_at = now();
    end if;
    return jsonb_build_object(
      'ok', true, 'code', v_code, 'bundleId', v_existing.id, 'grantedForMe', v_for_me
    );
  end if;

  insert into public.lecture_seat_bundles (classroom_id, buyer_id, seats_total, reference)
    values (p_classroom, p_buyer, v_seats, v_ref)
  returning id into v_bundle;

  -- Mint the claimable code only when there are sharable seats behind it.
  if v_shareable >= 1 then
    v_code := public._lecture_invite_code();
    insert into public.lecture_classroom_invites
      (classroom_id, kind, code, max_uses, used_count, created_by, bundle_id)
      values (p_classroom, 'bundle_link', v_code, v_shareable, 0, p_buyer, v_bundle);
  end if;

  if v_for_me then
    insert into public.lecture_classroom_members
      (classroom_id, user_id, role, status, seat_reference)
      values (p_classroom, p_buyer, 'member', 'active', v_ref)
      on conflict (classroom_id, user_id) do update
        set status = 'active',
            seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
            updated_at = now();
  end if;

  return jsonb_build_object(
    'ok', true, 'code', v_code, 'bundleId', v_bundle, 'grantedForMe', v_for_me
  );
end;
$$;

revoke all on function public.lecture_classroom_grant_bundle(text, uuid, uuid, integer, boolean)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_grant_bundle(text, uuid, uuid, integer, boolean)
  to service_role;


-- ------------------------------------------------------------
-- 9. OWNER MANAGEMENT — every one re-verifies ownership + active lecturer
--    inside the definer; the API never trusts a client "classroom owner".
-- ------------------------------------------------------------
create or replace function public._lecture_room_of_owner(
  p_owner uuid,
  p_classroom uuid
)
returns public.lecture_classrooms
language sql
set search_path = public
as $$
  select c.*
    from public.lecture_classrooms c
   where c.id = p_classroom
     and c.owner_id = p_owner
     and exists (
       select 1 from public.lecturer_permissions lp
        where lp.user_id = p_owner and lp.revoked_at is null
     )
     and c.owner_id in (
       select m2.user_id from public.lecture_classroom_members m2
        where m2.classroom_id = c.id and m2.role = 'owner' and m2.status = 'active'
     );
$$;

revoke all on function public._lecture_room_of_owner(uuid, uuid) from public, anon, authenticated;
grant execute on function public._lecture_room_of_owner(uuid, uuid) to service_role;

-- revoke/restore a member (the OWNER cannot be the target)
create or replace function public.lecture_classroom_set_member(
  p_owner uuid,
  p_classroom uuid,
  p_member uuid,
  p_removed boolean
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_new_status text := case when coalesce(p_removed, true) then 'removed' else 'active' end;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  if p_member = p_owner then
    return jsonb_build_object('ok', false, 'error', 'OWNER_TARGET');
  end if;

  update public.lecture_classroom_members
     set status = v_new_status,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_member
     and role = 'member';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  return jsonb_build_object('ok', true, 'status', v_new_status);
end;
$$;

revoke all on function public.lecture_classroom_set_member(uuid, uuid, uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_set_member(uuid, uuid, uuid, boolean)
  to service_role;

-- a member VOLUNTARILY leaves (owner refuses; seat history preserved)
create or replace function public.lecture_classroom_leave(
  p_user uuid,
  p_classroom uuid
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  update public.lecture_classroom_members
     set status = 'removed',
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_user
     and role = 'member'
     and status = 'active';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_classroom_leave(uuid, uuid) from public, anon, authenticated;
grant execute on function public.lecture_classroom_leave(uuid, uuid) to service_role;

-- change the replay window. Widening is applied to non-expired published
-- notes in v115; for now the classroom default changes safely.
create or replace function public.lecture_classroom_set_window(
  p_owner uuid,
  p_classroom uuid,
  p_days smallint
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_cfg       jsonb;
  v_room      public.lecture_classrooms;
  v_max       int;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);
  v_max := coalesce((v_cfg->>'max_replay_window_days')::int, 90);

  if p_days is null or p_days < 1 or p_days > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW', 'max', v_max);
  end if;

  update public.lecture_classrooms
     set replay_window_days = p_days,
         updated_at = now()
   where id = p_classroom;

  return jsonb_build_object('ok', true, 'replayWindowDays', p_days);
end;
$$;

revoke all on function public.lecture_classroom_set_window(uuid, uuid, smallint)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_set_window(uuid, uuid, smallint)
  to service_role;

-- archive / re-open a classroom (open codes refuse archived rooms)
create or replace function public.lecture_classroom_set_status(
  p_owner uuid,
  p_classroom uuid,
  p_status text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
begin
  if p_status not in ('active', 'archived') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STATUS');
  end if;

  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_classrooms
     set status = p_status,
         updated_at = now()
   where id = p_classroom;

  return jsonb_build_object('ok', true, 'status', p_status);
end;
$$;

revoke all on function public.lecture_classroom_set_status(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_set_status(uuid, uuid, text)
  to service_role;

-- owner mints an OPEN join code (bounded uses, optional expiry in days)
create or replace function public.lecture_classroom_invite_open(
  p_owner uuid,
  p_classroom uuid,
  p_max_uses integer default null,
  p_expire_days integer default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_cfg    jsonb;
  v_room   public.lecture_classrooms;
  v_uses   integer;
  v_expiry timestamptz;
  v_code   text;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_ARCHIVED');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);
  v_uses := p_max_uses;
  if v_uses is not null and (v_uses < 1 or v_uses > coalesce((v_cfg->>'invite_max_uses')::int, 200)) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_MAX_USES');
  end if;

  if p_expire_days is not null and (p_expire_days < 1 or p_expire_days > 365) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_EXPIRY');
  end if;
  v_expiry := case when p_expire_days is null then null
                   else now() + make_interval(days => p_expire_days) end;

  v_code := public._lecture_invite_code();
  insert into public.lecture_classroom_invites
    (classroom_id, kind, code, max_uses, used_count, expires_at, created_by)
    values (p_classroom, 'open', v_code, v_uses, 0, v_expiry, p_owner);

  return jsonb_build_object('ok', true, 'code', v_code,
    'maxUses', v_uses, 'expiresAt', v_expiry);
end;
$$;

revoke all on function public.lecture_classroom_invite_open(uuid, uuid, integer, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_invite_open(uuid, uuid, integer, integer)
  to service_role;

-- owner revokes an invite they minted (paid bundles revocation is NOT possible
-- once feet are promised: revoked bundle codes keep working to honour money).
create or replace function public.lecture_classroom_invite_revoke(
  p_owner uuid,
  p_classroom uuid,
  p_code text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_used int;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select used_count into v_used
    from public.lecture_classroom_invites
   where code = btrim(coalesce(p_code, ''))
     and classroom_id = p_classroom
     and kind = 'open';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  update public.lecture_classroom_invites
     set revoked = true
   where code = btrim(coalesce(p_code, ''))
     and classroom_id = p_classroom
     and kind = 'open';

  return jsonb_build_object('ok', true, 'usedCount', v_used);
end;
$$;

revoke all on function public.lecture_classroom_invite_revoke(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.lecture_classroom_invite_revoke(uuid, uuid, text)
  to service_role;


notify pgrst, 'reload schema';

-- ============================================================
-- DONE. Re-run safe. See AGENTS.md for the applied status.
-- ============================================================
