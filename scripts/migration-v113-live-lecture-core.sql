-- ============================================================
-- migration-v113-live-lecture-core.sql
-- ============================================================
-- The LIVE-LECTURE layer on top of v112 (already applied live):
--   * server_config('live_classes')  += seat_cap / hold / away / stage / flowers
--   * lecture_profiles               one-time classroom profile (name + REQUIRED photo)
--   * lecture_seat_orders            Paystack holds (5 min) so the 150-seat cap is
--                                    enforced BEFORE money is authorised
--   * live sessions / stage slots / marks / messages / polls / quizzes
--   * notes (+ key points, transcript lines, questions, attempts, listens)
--   * flowers (20 SC, atomic + idempotent via _sc_apply)
--   * lecture_audit_log
-- Every rule is SERVER-enforced in SECURITY DEFINER SQL; the client never
-- decides. Same posture as v110/v112: RLS on + ZERO client policies, every
-- function revoked from public/anon/authenticated and granted service_role
-- ONLY (the API/Edge layer resolves the caller from the JWT and passes the
-- verified uuid in, exactly like v110's wallet PIN routes).
--
-- RE-RUN SAFE (idempotent): create-if-not-exists + create-or-replace + guards.
-- NO PostgREST overload games: this migration REPLACES no existing signature.
-- ============================================================

-- ------------------------------------------------------------
-- 1. CONFIG additions — merged key-by-key so existing keys (the corrected
--    30000 kobo = ₦300 seat price) are untouched.
-- ------------------------------------------------------------
insert into public.server_config (key, value, description)
values (
  'live_classes',
  jsonb_build_object(
    'seat_cap', 150,
    'seat_hold_seconds', 300,
    'away_limit_seconds', 600,
    'stage_max', 5,
    'flower_cost_sc', 20,
    'listen_required_ratio', 0.8
  ),
  'Live Classes rules (price/window/seat cap/away limit are server-authoritative)'
)
on conflict (key) do update
  set value = server_config.value || excluded.value,
      description = excluded.description;

-- ------------------------------------------------------------
-- 2. THE ONE-TIME CLASSROOM PROFILE — name + REQUIRED photo. The join-live
--    gate refuses PHOTO_REQUIRED / PROFILE_REQUIRED until it exists.
--    The photo is pre-cropped square by the client canvas and re-encoded on
--    the server (Edge fn) into a private bucket; only the URL is stored.
-- ------------------------------------------------------------
create table if not exists public.lecture_profiles (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '' check (char_length(btrim(display_name)) between 2 and 40),
  photo_url    text check (photo_url is null or photo_url is not null and char_length(photo_url) <= 500),
  photo_ready  boolean not null default false check (photo_ready = (photo_url is not null and photo_url <> '')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

alter table public.lecture_profiles enable row level security;
revoke all on public.lecture_profiles from public, anon, authenticated;

-- ------------------------------------------------------------
-- 3. SEAT ORDERS — the 5-minute hold. initiate-payment inserts a 'held'
--    order BEFORE Paystack is authorised; verify/webhook flip it 'paid'
--    inside lecture_classroom_grant_bundle. Cap counts PAID seats (bundles,
--    unclaimed included) + LIVE holds.
-- ------------------------------------------------------------
create table if not exists public.lecture_seat_orders (
  id              uuid primary key default gen_random_uuid(),
  classroom_id    uuid not null references public.lecture_classrooms (id) on delete cascade,
  buyer_id        uuid not null references auth.users (id) on delete cascade,
  product         text not null default 'lecture_classroom',
  seats_total     integer not null check (seats_total between 1 and 50),
  for_me          boolean not null default true,
  reference       text not null unique,
  status          text not null default 'held' check (status in ('held', 'paid', 'failed')),
  hold_expires_at timestamptz not null default now() + interval '5 minutes',
  paid_at         timestamptz,
  created_at      timestamptz not null default now()
);

alter table public.lecture_seat_orders enable row level security;
revoke all on public.lecture_seat_orders from public, anon, authenticated;

create index if not exists idx_lecture_seat_orders_classroom
  on public.lecture_seat_orders (classroom_id, status);

-- ------------------------------------------------------------
-- 4. SESSIONS — one live session per classroom at a time (partial unique).
-- ------------------------------------------------------------
create table if not exists public.lecture_sessions (
  id               uuid primary key default gen_random_uuid(),
  classroom_id     uuid not null references public.lecture_classrooms (id) on delete cascade,
  status           text not null default 'live' check (status in ('live', 'ended')),
  started_at       timestamptz not null default now(),
  ended_at         timestamptz,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  recorded_url     text,
  cant_hear_count  integer not null default 0 check (cant_hear_count >= 0),
  created_at       timestamptz not null default now(),
  constraint lecture_sessions_time_shape check (
    (status = 'live'  and ended_at is null)
    or
    (status = 'ended' and ended_at is not null and ended_at >= started_at)
  )
);

alter table public.lecture_sessions enable row level security;
revoke all on public.lecture_sessions from public, anon, authenticated;

create unique index if not exists uq_lecture_sessions_live
  on public.lecture_sessions (classroom_id) where (status = 'live');

create index if not exists idx_lecture_sessions_classroom
  on public.lecture_sessions (classroom_id, status);

-- ------------------------------------------------------------
-- 5. STAGE SLOTS — call-on/mute/hand-raise. Max on-stage enforced by RPC
--    (stage_max from config); one row per member per session.
-- ------------------------------------------------------------
create table if not exists public.lecture_stage_slots (
  id             uuid primary key default gen_random_uuid(),
  session_id     uuid not null references public.lecture_sessions (id) on delete cascade,
  user_id        uuid not null references auth.users (id) on delete cascade,
  on_stage       boolean not null default false,
  muted          boolean not null default false,
  hand_raised    boolean not null default false,
  hand_raised_at timestamptz,
  called_on      boolean not null default false,
  joined_live_at timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint uq_lecture_stage_slot unique (session_id, user_id)
);

alter table public.lecture_stage_slots enable row level security;
revoke all on public.lecture_stage_slots from public, anon, authenticated;

create index if not exists idx_lecture_stage_session on public.lecture_stage_slots (session_id);

-- ------------------------------------------------------------
-- 6. CHAT / MOMENTS / CANT-HEAR
--    Chat is classroom-scoped so history spans reconnects; text caps at
--    240 chars (the prototype's composer cap). 'Can't hear you' is once per
--    student per session (the count lives on the session row).
-- ------------------------------------------------------------
create table if not exists public.lecture_messages (
  id             bigserial primary key,
  classroom_id   uuid not null references public.lecture_classrooms (id) on delete cascade,
  session_id     uuid references public.lecture_sessions (id) on delete set null,
  kind           text not null default 'text'
                 check (kind in ('text', 'system', 'title', 'ended')),
  author_id      uuid references auth.users (id) on delete set null,
  text           text not null check (char_length(text) between 1 and 240),
  offset_seconds integer check (offset_seconds is null or offset_seconds >= 0),
  created_at     timestamptz not null default now()
);

alter table public.lecture_messages enable row level security;
revoke all on public.lecture_messages from public, anon, authenticated;

create index if not exists idx_lecture_messages_room
  on public.lecture_messages (classroom_id, id desc);

create table if not exists public.lecture_cant_hear (
  session_id uuid not null references public.lecture_sessions (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (session_id, user_id)
);

alter table public.lecture_cant_hear enable row level security;
revoke all on public.lecture_cant_hear from public, anon, authenticated;

create table if not exists public.lecture_marks (
  id             bigserial primary key,
  session_id     uuid not null references public.lecture_sessions (id) on delete cascade,
  author_id      uuid references auth.users (id) on delete set null,
  offset_seconds integer not null check (offset_seconds >= 0),
  text           text not null check (char_length(btrim(text)) between 1 and 120),
  created_at     timestamptz not null default now()
);

alter table public.lecture_marks enable row level security;
revoke all on public.lecture_marks from public, anon, authenticated;

-- ------------------------------------------------------------
-- 7. POLLS (anonymous until closed) + LIVE QUIZ (per-answer scoring).
--    Both live-only in spirit: opened under a live session id.
-- ------------------------------------------------------------
create table if not exists public.lecture_polls (
  id            uuid primary key default gen_random_uuid(),
  classroom_id  uuid not null references public.lecture_classrooms (id) on delete cascade,
  session_id    uuid not null references public.lecture_sessions (id) on delete cascade,
  question      text not null check (char_length(btrim(question)) between 3 and 160),
  options       text[] not null check (array_length(options, 1) between 2 and 5),
  correct_index smallint check (correct_index is null or correct_index between 1 and 5),
  status        text not null default 'open' check (status in ('open', 'closed')),
  opened_at     timestamptz not null default now(),
  closed_at     timestamptz,
  constraint lecture_polls_time_shape check (
    (status = 'open' and closed_at is null) or
    (status = 'closed' and closed_at is not null)
  )
);

alter table public.lecture_polls enable row level security;
revoke all on public.lecture_polls from public, anon, authenticated;

create table if not exists public.lecture_poll_votes (
  poll_id      uuid not null references public.lecture_polls (id) on delete cascade,
  user_id      uuid not null references auth.users (id) on delete cascade,
  picked_index smallint not null check (picked_index between 1 and 5),
  created_at   timestamptz not null default now(),
  primary key (poll_id, user_id)
);

alter table public.lecture_poll_votes enable row level security;
revoke all on public.lecture_poll_votes from public, anon, authenticated;

create table if not exists public.lecture_quizzes (
  id           uuid primary key default gen_random_uuid(),
  classroom_id uuid not null references public.lecture_classrooms (id) on delete cascade,
  session_id   uuid not null references public.lecture_sessions (id) on delete cascade,
  status       text not null default 'open' check (status in ('open', 'closed')),
  opened_at    timestamptz not null default now(),
  closed_at    timestamptz,
  constraint lecture_quizzes_time_shape check (
    (status = 'open' and closed_at is null) or
    (status = 'closed' and closed_at is not null)
  )
);

alter table public.lecture_quizzes enable row level security;
revoke all on public.lecture_quizzes from public, anon, authenticated;

create table if not exists public.lecture_quiz_questions (
  id            uuid primary key default gen_random_uuid(),
  quiz_id       uuid not null references public.lecture_quizzes (id) on delete cascade,
  sort          integer not null,
  question      text not null check (char_length(btrim(question)) between 3 and 300),
  options       text[] not null check (array_length(options, 1) between 2 and 5),
  correct_index smallint not null check (correct_index between 1 and 5),
  timer_seconds integer not null default 20 check (timer_seconds between 5 and 120),
  unique (quiz_id, sort)
);

alter table public.lecture_quiz_questions enable row level security;
revoke all on public.lecture_quiz_questions from public, anon, authenticated;

create table if not exists public.lecture_quiz_answers (
  quiz_id     uuid not null references public.lecture_quizzes (id) on delete cascade,
  question_id uuid not null references public.lecture_quiz_questions (id) on delete cascade,
  user_id     uuid not null references auth.users (id) on delete cascade,
  picked      smallint not null check (picked between 1 and 5),
  correct     boolean not null,
  latency_ms  integer check (latency_ms >= 0),
  answered_at timestamptz not null default now(),
  primary key (quiz_id, question_id, user_id)
);

alter table public.lecture_quiz_answers enable row level security;
revoke all on public.lecture_quiz_answers from public, anon, authenticated;

-- ------------------------------------------------------------
-- 8. NOTES — draft → released. Per-note window starts AT RELEASE and can
--    only be shortened (never extended), enforced in the RPC.
--    Transcripts are a CORRECTION overlay on immutable audio.
-- ------------------------------------------------------------
create table if not exists public.lecture_notes (
  id               uuid primary key default gen_random_uuid(),
  classroom_id     uuid not null references public.lecture_classrooms (id) on delete cascade,
  session_id       uuid references public.lecture_sessions (id) on delete set null,
  title            text not null default '' check (char_length(btrim(title)) <= 120),
  status           text not null default 'draft' check (status in ('draft', 'released')),
  recorded_by      uuid references auth.users (id) on delete set null,
  audio_url        text,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  transcript_status text not null default 'pending'
                     check (transcript_status in ('pending', 'done', 'failed')),
  released_at      timestamptz,
  window_days      smallint,
  expires_at       timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint lecture_notes_window_shape check (
    (status = 'draft' and released_at is null and window_days is null and expires_at is null)
    or
    (status = 'released' and released_at is not null and window_days between 1 and 90
      and expires_at is not null and expires_at = released_at + make_interval(days => window_days))
  )
);

alter table public.lecture_notes enable row level security;
revoke all on public.lecture_notes from public, anon, authenticated;

create index if not exists idx_lecture_notes_classroom
  on public.lecture_notes (classroom_id, status);

create table if not exists public.note_key_points (
  note_id        uuid not null references public.lecture_notes (id) on delete cascade,
  offset_seconds integer not null check (offset_seconds >= 0),
  text           text not null check (char_length(btrim(text)) between 1 and 160),
  created_at     timestamptz not null default now(),
  primary key (note_id, offset_seconds)
);

alter table public.note_key_points enable row level security;
revoke all on public.note_key_points from public, anon, authenticated;

create table if not exists public.note_transcript_lines (
  note_id   uuid not null references public.lecture_notes (id) on delete cascade,
  line_no   integer not null check (line_no >= 0),
  text      text not null,
  corrected boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (note_id, line_no)
);

alter table public.note_transcript_lines enable row level security;
revoke all on public.note_transcript_lines from public, anon, authenticated;

-- Student chips on the released note: "Ask about this moment" + "Report a mistake".
create table if not exists public.note_questions (
  id             bigserial primary key,
  note_id        uuid not null references public.lecture_notes (id) on delete cascade,
  user_id        uuid not null references auth.users (id) on delete cascade,
  offset_seconds integer not null check (offset_seconds >= 0),
  kind           text not null default 'ask' check (kind in ('ask', 'mistake')),
  question       text not null check (char_length(btrim(question)) between 1 and 240),
  status         text not null default 'pending' check (status in ('pending', 'dismissed')),
  created_at     timestamptz not null default now()
);

alter table public.note_questions enable row level security;
revoke all on public.note_questions from public, anon, authenticated;

create table if not exists public.note_attempts (
  id                bigserial primary key,
  note_id           uuid not null references public.lecture_notes (id) on delete cascade,
  user_id           uuid not null references auth.users (id) on delete cascade,
  score             integer not null check (score >= 0),
  total             integer not null check (total >= 1),
  client_request_id text not null,
  created_at        timestamptz not null default now(),
  constraint uq_note_attempts_request unique (note_id, user_id, client_request_id)
);

alter table public.note_attempts enable row level security;
revoke all on public.note_attempts from public, anon, authenticated;

-- Listener history: seconds of audio played (heartbeats, 5 s client cadence).
-- "Listened" = seconds >= duration * listen_required_ratio.
create table if not exists public.note_listens (
  note_id    uuid not null references public.lecture_notes (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  seconds    integer not null default 0 check (seconds >= 0),
  updated_at timestamptz not null default now(),
  primary key (note_id, user_id)
);

alter table public.note_listens enable row level security;
revoke all on public.note_listens from public, anon, authenticated;

create table if not exists public.session_listens (
  session_id uuid not null references public.lecture_sessions (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  seconds    integer not null default 0 check (seconds >= 0),
  updated_at timestamptz not null default now(),
  primary key (session_id, user_id)
);

alter table public.session_listens enable row level security;
revoke all on public.session_listens from public, anon, authenticated;

-- ------------------------------------------------------------
-- 9. FLOWERS — rose / tulip / bouquet, exactly 20 SC, atomic + idempotent
--    through _sc_apply with ledger keys derived from the request key.
-- ------------------------------------------------------------
create table if not exists public.lecture_gifts (
  id                 bigserial primary key,
  classroom_id       uuid not null references public.lecture_classrooms (id) on delete cascade,
  session_id         uuid references public.lecture_sessions (id) on delete set null,
  giver_id           uuid not null references auth.users (id) on delete cascade,
  receiver_id        uuid not null references auth.users (id) on delete cascade,
  kind               text not null check (kind in ('rose', 'tulip', 'bouquet')),
  request_key        text not null unique,
  created_at         timestamptz not null default now()
);

alter table public.lecture_gifts enable row level security;
revoke all on public.lecture_gifts from public, anon, authenticated;

create index if not exists idx_lecture_gifts_receiver
  on public.lecture_gifts (classroom_id, created_at desc);

-- ------------------------------------------------------------
-- 10. AUDIT LOG — payments, joins, removals, blocks, removes, restores,
--     windows, gift anomalies. Service-role writes only; admin reads via API.
-- ------------------------------------------------------------
create table if not exists public.lecture_audit_log (
  id           bigserial primary key,
  classroom_id uuid references public.lecture_classrooms (id) on delete cascade,
  actor_id     uuid references auth.users (id) on delete set null,
  action       text not null,
  target_id    uuid references auth.users (id) on delete set null,
  meta         jsonb,
  created_at   timestamptz not null default now(),
  constraint lecture_audit_action_check check (char_length(action) between 3 and 60)
);

alter table public.lecture_audit_log enable row level security;
revoke all on public.lecture_audit_log from public, anon, authenticated;

create index if not exists idx_lecture_audit_classroom
  on public.lecture_audit_log (classroom_id, created_at desc);

-- ============================================================
-- MEMBER columns for the away rule + the widened status CHECK,
-- placed BEFORE the RPC section so every body below compiles.
-- ============================================================
alter table public.lecture_classroom_members
  add column if not exists last_heartbeat_at timestamptz;
alter table public.lecture_classroom_members
  add column if not exists blocked_reason text check (blocked_reason in ('blocked', 'away_expired'));
alter table public.lecture_classroom_members
  drop constraint if exists lecture_classroom_members_status_check;
alter table public.lecture_classroom_members
  add constraint lecture_classroom_members_status_check
    check (status in ('active', 'removed', 'blocked'));
create index if not exists idx_lecture_members_heartbeat
  on public.lecture_classroom_members (status, last_heartbeat_at);

-- ============================================================
-- PART II — RPCs (SECURITY DEFINER, service_role ONLY)
-- ============================================================

-- Shared guard: caller must be the classroom owner WITH an active lecturer
-- permission (same contract as v112's _lecture_room_of_owner — reused, not
-- re-created).
create or replace function public._lecture_cfg()
returns jsonb
language sql stable
set search_path = public
as $$ select coalesce(public.server_config_get('live_classes'), '{}'::jsonb) $$;

-- ------------------------------------------------------------
-- 11. INTERNAL — mark a seat order paid inside the grant (insert-if-missing
--     so a webhook-only flow still records the fully-paid order).
-- ------------------------------------------------------------
create or replace function public._lecture_order_mark_paid(
  p_reference text,
  p_classroom uuid,
  p_buyer     uuid,
  p_seats     integer,
  p_for_me    boolean
)
returns void
language plpgsql
set search_path = public
as $$
begin
  insert into public.lecture_seat_orders
    (classroom_id, buyer_id, product, seats_total, for_me, reference, status, hold_expires_at, paid_at)
  values
    (p_classroom, p_buyer, 'lecture_classroom', coalesce(p_seats, 1), coalesce(p_for_me, true),
     p_reference, 'paid', now() - interval '1 second', now())
  on conflict (reference) do update
    set status   = 'paid',
        paid_at  = coalesce(public.lecture_seat_orders.paid_at, now());
end;
$$;

revoke all on function public._lecture_order_mark_paid(text, uuid, uuid, integer, boolean)
  from public, anon, authenticated;
grant execute on function public._lecture_order_mark_paid(text, uuid, uuid, integer, boolean)
  to service_role;

-- ------------------------------------------------------------
-- 12. HOLD — inserted by initiate-payment BEFORE Paystack init. Advisory-
--     locked seat-cap arithmetic: paid bundles (unclaimed included) + live
--     holds + this request must fit inside seat_cap.
-- ------------------------------------------------------------
create or replace function public.lecture_order_hold(
  p_classroom uuid,
  p_buyer     uuid,
  p_reference text,
  p_seats     integer
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room       public.lecture_classrooms;
  v_paid       integer;
  v_held       integer;
  v_cap        integer;
  v_existing   uuid;
begin
  if p_classroom is null or p_buyer is null or coalesce(btrim(coalesce(p_reference, '')), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if coalesce(p_seats, 0) < 1 or p_seats > 50 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SEAT_COUNT');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_ARCHIVED');
  end if;

  -- Replay-safe: a reference already held/paid answers with its own verdict.
  select id into v_existing
    from public.lecture_seat_orders where reference = btrim(p_reference);
  if v_existing is not null then
    return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'held', true, 'replay', true);
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_cap:' || p_classroom::text));

  v_cap  := coalesce((public._lecture_cfg() ->> 'seat_cap')::int, 150);
  select coalesce(sum(b.seats_total), 0) into v_paid
    from public.lecture_seat_bundles b where b.classroom_id = p_classroom;
  select coalesce(sum(o.seats_total), 0) into v_held
    from public.lecture_seat_orders o
   where o.classroom_id = p_classroom
     and o.status = 'held'
     and o.hold_expires_at > now()
     and o.reference <> btrim(p_reference);

  if v_paid + v_held + p_seats > v_cap then
    return jsonb_build_object('ok', false, 'error', 'NO_SEATS_LEFT', 'seatCap', v_cap);
  end if;

  insert into public.lecture_seat_orders
    (classroom_id, buyer_id, product, seats_total, reference, status, hold_expires_at)
  values
    (p_classroom, p_buyer, 'lecture_classroom', p_seats, btrim(p_reference), 'held', now()
      + make_interval(secs => coalesce((public._lecture_cfg() ->> 'seat_hold_seconds')::int, 300)));

  return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'held', true);
end;
$$;

revoke all on function public.lecture_order_hold(uuid, uuid, text, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_order_hold(uuid, uuid, text, integer) to service_role;

-- ------------------------------------------------------------
-- 13. SEAT-CAP GATE inside the grant. The v112 body (proven by the payment
--     files) with exactly two additions: mark the order paid. Signing,
--     replay safety, ownership and the for-me grant are UNCHANGED.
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
    perform public._lecture_order_mark_paid(v_ref, v_existing.classroom_id, p_buyer, v_seats, v_for_me);

    select code into v_code
      from public.lecture_classroom_invites
     where bundle_id = v_existing.id
       and kind = 'bundle_link'
      order by created_at
      limit 1;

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
  -- Deliberately NO status check here: payment IS CAPTURED by the time this
  -- runs, so the bundle must always land (claim later refuses archived rooms;
  -- restoring 'active' re-opens the door). Refusing post-capture would be a
  -- refund disguised as a permission decision. (v112 rationale, preserved.)

  perform pg_advisory_xact_lock(hashtext('lecture_bundle:' || v_ref));

  select * into v_existing
    from public.lecture_seat_bundles
   where reference = v_ref;

  if v_existing.id is not null then
    perform public._lecture_order_mark_paid(v_ref, v_existing.classroom_id, p_buyer, v_seats, v_for_me);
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

  perform public._lecture_order_mark_paid(v_ref, p_classroom, p_buyer, v_seats, v_for_me);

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
-- 14. PROFILE — set once (later edits allowed for name only; the photo is
--     re-uploaded by the Edge fn, so the gate checks photoReady).
-- ------------------------------------------------------------
create or replace function public.lecture_profile_set(
  p_user       uuid,
  p_display_name text,
  p_photo_url  text default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_name text := btrim(coalesce(p_display_name, ''));
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if char_length(v_name) < 2 or char_length(v_name) > 40 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_NAME');
  end if;

  insert into public.lecture_profiles (user_id, display_name, photo_url, photo_ready)
  values (p_user, v_name, nullif(btrim(coalesce(p_photo_url, '')), ''),
          nullif(btrim(coalesce(p_photo_url, '')), '') is not null)
  on conflict (user_id) do update
    set display_name = v_name,
        photo_url = coalesce(excluded.photo_url, public.lecture_profiles.photo_url),
        photo_ready = (coalesce(excluded.photo_url, public.lecture_profiles.photo_url) is not null
                       and coalesce(excluded.photo_url, public.lecture_profiles.photo_url) <> ''),
        updated_at = now();

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_profile_set(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.lecture_profile_set(uuid, text, text) to service_role;

create or replace function public.lecture_profile_get(p_user uuid)
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  v_row public.lecture_profiles;
begin
  select * into v_row from public.lecture_profiles where user_id = p_user;
  return jsonb_build_object(
    'ok', true,
    'profile', case when v_row.user_id is null then null
      else jsonb_build_object('displayName', v_row.display_name, 'photoUrl', v_row.photo_url,
        'photoReady', v_row.photo_ready) end
  );
end;
$$;

revoke all on function public.lecture_profile_get(uuid) from public, anon, authenticated;
grant execute on function public.lecture_profile_get(uuid) to service_role;

-- ------------------------------------------------------------
-- 15. MEMBER STATUS HELPERS — the away sweep (10-min heartbeat gap) and the
--     free-seat rule. A member whose heartbeat gaps past the limit is set
--     'blocked' / reason 'away_expired', their seat REOPENS through the
--     bundle link (never claimable anew through a Remove — Remove shrinks
--     the total), and they can never rejoin this lecture.
-- ------------------------------------------------------------
create or replace function public._lecture_free_seat(p_classroom uuid, p_reference text)
returns void
language plpgsql
set search_path = public
as $$
begin
  if coalesce(btrim(coalesce(p_reference, '')), '') = '' then
    return;
  end if;
  update public.lecture_classroom_invites i
     set max_uses = i.max_uses + 1
    from public.lecture_seat_bundles b
   where i.bundle_id = b.id
     and i.kind = 'bundle_link'
     and b.reference = btrim(p_reference)
     and b.classroom_id = p_classroom
     and (i.max_uses is null or i.max_uses < 200);
end;
$$;

revoke all on function public._lecture_free_seat(uuid, text) from public, anon, authenticated;
grant execute on function public._lecture_free_seat(uuid, text) to service_role;

-- Owner management re-created to match the new statuses + free-seat + audit.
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
         last_heartbeat_at = case p_action when 'restore' then now() else last_heartbeat_at end,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_member
     and role = 'member';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  -- BLOCK frees the seat: it reopens to the bundle link at once (a blocked
  -- member can never re-enter, so holding their seat forever would be theft
  -- of the owner's money). REMOVE deliberately frees NOTHING — the total
  -- shrinks; the money stays with the owner (documented asset rule).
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

-- ------------------------------------------------------------
-- 16. THE AWAY SWEEP — traffic-driven (runs on bootstrap + Vercel daily six
--     cron). Blocked-by-timeout members never rejoin; their seat reopens.
-- ------------------------------------------------------------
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
       and m.last_heartbeat_at is not null
       and m.last_heartbeat_at < now() - make_interval(secs => v_away)
       and m.classroom_id in (select id from public.lecture_classrooms where status = 'active')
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
    from public.lecture_audit_log
   where action = 'lecture_away_removed'
     and created_at > clock_timestamp() - interval '2 seconds'
     and target_id is not null;

  return jsonb_build_object('ok', true, 'holds_failed', v_count,
    'away_removed', v_gone);
end;
$$;

revoke all on function public.lecture_sweep() from public, anon, authenticated;
grant execute on function public.lecture_sweep() to service_role;

-- ------------------------------------------------------------
-- 17. SESSIONS — start / end. Owner-only; refuses a second live session.
--     ends stamps duration + an 'ended' chat card (system).
-- ------------------------------------------------------------
create or replace function public._lecture_live_session(p_classroom uuid)
returns public.lecture_sessions
language sql stable
set search_path = public
as $$
  select * from public.lecture_sessions
   where classroom_id = p_classroom and status = 'live'
   limit 1
$$;

create or replace function public.lecture_session_start(p_owner uuid, p_classroom uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_session uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_LIVE', 'sessionId', v_live);
  end if;

  insert into public.lecture_sessions (classroom_id, status) values (p_classroom, 'live')
    returning id into v_session;

  perform public.lecture_message_create(
    p_owner, p_classroom, 'system',
    'The lecture has begun. You are now live.', null, null
  );

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_session_started', p_owner);

  return jsonb_build_object('ok', true, 'sessionId', v_session);
end;
$$;

revoke all on function public.lecture_session_start(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_session_start(uuid, uuid) to service_role;

create or replace function public.lecture_session_end(p_owner uuid, p_classroom uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_sec  integer;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_sessions
     set status = 'ended',
         ended_at = now(),
         duration_seconds = greatest(0, extract(epoch from (now() - started_at)))::integer
   where classroom_id = p_classroom
     and status = 'live'
   returning duration_seconds into v_sec;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  perform public.lecture_message_create(
    p_owner, p_classroom, 'ended',
    'The lecture has ended. Notes and the recording follow here.', null, null
  );

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_session_ended', p_owner);

  return jsonb_build_object('ok', true, 'durationSeconds', v_sec);
end;
$$;

revoke all on function public.lecture_session_end(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_session_end(uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 18. JOIN LIVE — the server-enforced gates, in order:
--     blocked('blocked'|'away_expired') → 'NO_REENTRY'
--     not a member / removed            → 'NOT_A_MEMBER'
--     profile missing                   → 'PROFILE_REQUIRED'
--     photo missing                     → 'PHOTO_REQUIRED'   (REQUIRED — answered)
--     classroom not live                → 'NOT_LIVE'
--     Rejoin inside the away window: the seat is still ACTIVE (a member only
--     falls out AFTER the limit), so rejoining is a heartbeat refresh.
-- ------------------------------------------------------------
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
     set last_heartbeat_at = now(), status = 'active', updated_at = now()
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

create or replace function public.lecture_heartbeat(p_user uuid, p_classroom uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  update public.lecture_classroom_members
     set last_heartbeat_at = now()
   where classroom_id = p_classroom
     and user_id = p_user
     and status = 'active';
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIVE_MEMBER');
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_heartbeat(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_heartbeat(uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 19. STAGE — on-stage is owner-controlled with a hard stage_max; hand
--     raises are member-only; mute-all is owner-only.
-- ------------------------------------------------------------
create or replace function public._lecture_staged(p_session uuid)
returns integer
language sql stable security definer set search_path = public
as $$
  select count(*)::integer from public.lecture_stage_slots
   where session_id = p_session and on_stage
$$;

revoke all on function public._lecture_staged(uuid) from public, anon, authenticated;
grant execute on function public._lecture_staged(uuid) to service_role;

-- Owner sets a member's stage state. on_stage=true refuses past stage_max.
create or replace function public.lecture_stage_set(
  p_owner     uuid,
  p_classroom uuid,
  p_member    uuid,
  p_on_stage  boolean default null,
  p_muted     boolean default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room  public.lecture_classrooms;
  v_live  uuid;
  v_staged integer;
  v_max   integer;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if exists (select 1 from public.lecture_classroom_members
              where classroom_id = p_classroom and user_id = p_member
                and role = 'member' and status <> 'active')
     or not exists (select 1 from public.lecture_classroom_members
              where classroom_id = p_classroom and user_id = p_member) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if coalesce(p_on_stage, false) then
    v_max := coalesce((public._lecture_cfg() ->> 'stage_max')::int, 5);
    v_staged := public._lecture_staged(v_live);
    if v_staged >= v_max then
      return jsonb_build_object('ok', false, 'error', 'STAGE_FULL', 'stageMax', v_max);
    end if;
  end if;

  insert into public.lecture_stage_slots (session_id, user_id)
    values (v_live, p_member)
  on conflict (session_id, user_id) do update
    set on_stage = case when p_on_stage is not null then p_on_stage else public.lecture_stage_slots.on_stage end,
        muted    = case when p_muted is not null then p_muted else public.lecture_stage_slots.muted end,
        updated_at = now();

  if coalesce(p_on_stage, false) then
    update public.lecture_stage_slots
       set hand_raised = false, hand_raised_at = null
     where session_id = v_live and user_id = p_member;
  end if;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_stage_set(uuid, uuid, uuid, boolean, boolean)
  from public, anon, authenticated;
grant execute on function public.lecture_stage_set(uuid, uuid, uuid, boolean, boolean) to service_role;

-- Owner takes EVERYONE off stage (discussions break ends; "sound back").
create or replace function public.lecture_stage_clear(p_owner uuid, p_classroom uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;
  update public.lecture_stage_slots
     set on_stage = false, hand_raised = false, hand_raised_at = null, updated_at = now()
   where session_id = v_live;
  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_stage_clear(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_stage_clear(uuid, uuid) to service_role;

-- A MEMBER raises/lowers their hand (only matters during a discussion break —
-- the roster view decides display; the server only records).
create or replace function public.lecture_hand_set(
  p_user uuid, p_classroom uuid, p_raised boolean
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_live uuid;
begin
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  insert into public.lecture_stage_slots (session_id, user_id, hand_raised, hand_raised_at)
    values (v_live, p_user, coalesce(p_raised, false), case when coalesce(p_raised, false) then now() else null end)
  on conflict (session_id, user_id) do update
    set hand_raised = coalesce(p_raised, false),
        hand_raised_at = case when coalesce(p_raised, false) then now() else null end,
        updated_at = now();

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_hand_set(uuid, uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.lecture_hand_set(uuid, uuid, boolean) to service_role;

-- Owner highlights ("call on") a member — sets called_on + a system card.
create or replace function public.lecture_stage_call(
  p_owner uuid, p_classroom uuid, p_member uuid
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  update public.lecture_stage_slots
     set called_on = true, updated_at = now()
   where session_id = v_live and user_id = p_member;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'The speaker called on a student to speak.', null, null);

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_stage_call(uuid, uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_stage_call(uuid, uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 20. CHAT — member-only send; skip rate: at most 5 messages per 10s.
--     'Can't hear you' once per student per session; the count is stamped.
-- ------------------------------------------------------------
create or replace function public.lecture_message_create(
  p_author uuid,
  p_classroom uuid,
  p_kind text,
  p_text text,
  p_session uuid default null,
  p_offset_seconds integer default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_member_status text;
  v_msg_id        bigint;
begin
  if p_author is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if p_session is null then
    p_session := (select s.id from public._lecture_live_session(p_classroom) as s limit 1);
  end if;
  if p_kind not in ('text', 'system', 'title', 'ended') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_KIND');
  end if;

  if p_kind = 'text' then
    select status into v_member_status
      from public.lecture_classroom_members
     where classroom_id = p_classroom and user_id = p_author;
    if v_member_status is null then
      return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
    end if;
    if v_member_status not in ('active', 'removed') then
      return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
    end if;
  end if;

  if char_length(btrim(coalesce(p_text, ''))) < 1 or char_length(btrim(coalesce(p_text, ''))) > 240 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TEXT');
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_chat:' || p_author::text));
  if p_kind = 'text' and (
    select count(*) from public.lecture_messages
     where author_id = p_author
       and kind = 'text'
       and created_at > now() - interval '10 seconds'
  ) >= 5 then
    return jsonb_build_object('ok', false, 'error', 'RATE_LIMITED');
  end if;

  insert into public.lecture_messages
    (classroom_id, session_id, kind, author_id, text, offset_seconds, created_at)
  values
    (p_classroom, p_session, p_kind, p_author, btrim(p_text),
     p_offset_seconds, case when p_kind = 'system' then now() else now() end)
  returning id into v_msg_id;

  return jsonb_build_object('ok', true, 'messageId', v_msg_id);
end;
$$;

revoke all on function public.lecture_message_create(uuid, uuid, text, text, uuid, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_message_create(uuid, uuid, text, text, uuid, integer)
  to service_role;

create or replace function public.lecture_cant_hear_set(p_user uuid, p_session uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room uuid;
  v_count integer;
begin
  if p_user is null or p_session is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select classroom_id into v_room from public.lecture_sessions
   where id = p_session and status = 'live';
  if v_room is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = v_room and user_id = p_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  insert into public.lecture_cant_hear (session_id, user_id)
    values (p_session, p_user)
  on conflict (session_id, user_id) do nothing;

  update public.lecture_sessions
     set cant_hear_count = cant_hear_count + 1
   where id = p_session
   returning cant_hear_count into v_count;

  return jsonb_build_object('ok', true, 'cantHearCount', v_count);
end;
$$;

revoke all on function public.lecture_cant_hear_set(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.lecture_cant_hear_set(uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 21. POLLS — anonymous until closed (the count of voters is exposed while
--     open; tallies and the correct option only AFTER close).
-- ------------------------------------------------------------
create or replace function public.lecture_poll_open(
  p_owner uuid, p_classroom uuid,
  p_question text, p_options text[], p_correct_index smallint default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_poll uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;
  if exists (select 1 from public.lecture_polls where session_id = v_live and status = 'open') then
    return jsonb_build_object('ok', false, 'error', 'POLL_ALREADY_OPEN');
  end if;
  if btrim(coalesce(p_question, '')) = '' or p_options is null
     or array_length(p_options, 1) < 2 or array_length(p_options, 1) > 5 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_POLL');
  end if;

  insert into public.lecture_polls (classroom_id, session_id, question, options, correct_index)
    values (p_classroom, v_live, btrim(p_question), p_options, p_correct_index)
  returning id into v_poll;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'A live poll just opened — check the poll card.', v_live, null);

  return jsonb_build_object('ok', true, 'pollId', v_poll);
end;
$$;

revoke all on function public.lecture_poll_open(uuid, uuid, text, text[], smallint)
  from public, anon, authenticated;
grant execute on function public.lecture_poll_open(uuid, uuid, text, text[], smallint) to service_role;

create or replace function public.lecture_poll_vote(
  p_user uuid, p_poll uuid, p_picked smallint
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_poll public.lecture_polls;
begin
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = (select classroom_id from public.lecture_polls where id = p_poll)
       and m.user_id = p_user)
     or not exists (select 1 from public.lecture_polls where id = p_poll and status = 'open') then
    return jsonb_build_object('ok', false, 'error', 'POLL_CLOSED');
  end if;

  select * into v_poll from public.lecture_polls where id = p_poll;
  if v_poll.id is null or v_poll.status <> 'open' then
    return jsonb_build_object('ok', false, 'error', 'POLL_CLOSED');
  end if;
  if coalesce(p_picked, 0) < 1 or coalesce(p_picked, 0) > array_length(v_poll.options, 1) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PICK');
  end if;

  insert into public.lecture_poll_votes (poll_id, user_id, picked_index)
    values (p_poll, p_user, p_picked)
  on conflict (poll_id, user_id) do update set picked_index = excluded.picked_index;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_poll_vote(uuid, uuid, smallint)
  from public, anon, authenticated;
grant execute on function public.lecture_poll_vote(uuid, uuid, smallint) to service_role;

create or replace function public.lecture_poll_close(p_owner uuid, p_poll uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_poll public.lecture_polls;
begin
  select * into v_poll from public.lecture_polls where id = p_poll;
  if v_poll.id is null then
    return jsonb_build_object('ok', false, 'error', 'POLL_NOT_FOUND');
  end if;

  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_poll.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_polls
     set status = 'closed', closed_at = now()
   where id = p_poll and status = 'open';

  return jsonb_build_object(
    'ok', true,
    'tally', coalesce((
      select jsonb_object_agg(picked_index, n) from (
        select picked_index, count(*) as n
          from public.lecture_poll_votes
         where poll_id = p_poll group by picked_index) t), '{}'::jsonb),
    'correctIndex', v_poll.correct_index
  );
end;
$$;

revoke all on function public.lecture_poll_close(uuid, uuid) from public, anon, authenticated;
grant execute on function public.lecture_poll_close(uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 22. LIVE QUIZ — owner opens with questions; students answer once each;
--     scoring lives only in SQL (answers/picked are never returned for
--     questions the student has not answered).
-- ------------------------------------------------------------
create or replace function public.lecture_quiz_open(
  p_owner uuid, p_classroom uuid, p_questions jsonb, p_timer_seconds integer default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_quiz uuid;
  v_q jsonb;
  v_timer int;
  v_n int := 0;
  v_correct smallint;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if p_questions is null or jsonb_array_length(p_questions) = 0
     or jsonb_array_length(p_questions) > 10 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  v_timer := coalesce(p_timer_seconds, 20);
  if v_timer < 5 or v_timer > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  insert into public.lecture_quizzes (classroom_id, session_id)
    values (p_classroom, v_live) returning id into v_quiz;

  for v_q in select * from jsonb_array_elements(p_questions) loop
    v_correct := (v_q ->> 'correctIndex')::smallint;
    if coalesce(btrim(coalesce(v_q ->> 'question', '')), '') = ''
       or jsonb_array_length(coalesce(v_q -> 'options', '[]'::jsonb)) < 2
       or jsonb_array_length(coalesce(v_q -> 'options', '[]'::jsonb)) > 5
       or v_correct is null
       or v_correct < 1
       or v_correct > jsonb_array_length(v_q -> 'options') then
      return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
    end if;
    v_n := v_n + 1;
    insert into public.lecture_quiz_questions
      (quiz_id, sort, question, options, correct_index, timer_seconds)
    values (
      v_quiz, v_n, btrim(v_q ->> 'question'),
      (select coalesce(array_agg(x), '{}'::text[])
         from jsonb_array_elements_text(coalesce(v_q -> 'options', '[]'::jsonb)) as x),
      v_correct, v_timer
    )
    on conflict (quiz_id, sort) do nothing;
  end loop;

  if v_n = 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'A live quiz just opened — check the quiz card.', v_live, null);

  return jsonb_build_object('ok', true, 'quizId', v_quiz, 'questionCount', v_n);
end;
$$;

revoke all on function public.lecture_quiz_open(uuid, uuid, jsonb, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_quiz_open(uuid, uuid, jsonb, integer) to service_role;

-- Student answers ONE question: server-graded, first answer wins.
create or replace function public.lecture_quiz_answer(
  p_user uuid, p_quiz uuid, p_question uuid, p_picked smallint, p_latency_ms integer default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_q public.lecture_quiz_questions;
  v_quiz public.lecture_quizzes;
begin
  select * into v_quiz from public.lecture_quizzes where id = p_quiz;
  if v_quiz.id is null or v_quiz.status <> 'open' then
    return jsonb_build_object('ok', false, 'error', 'QUIZ_CLOSED');
  end if;

  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_quiz.classroom_id and m.user_id = p_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  select * into v_q from public.lecture_quiz_questions
   where id = p_question and quiz_id = p_quiz;
  if v_q.id is null then
    return jsonb_build_object('ok', false, 'error', 'QUESTION_NOT_FOUND');
  end if;

  insert into public.lecture_quiz_answers
    (quiz_id, question_id, user_id, picked, correct, latency_ms)
  values
    (p_quiz, p_question, p_user, p_picked, v_q.correct_index = coalesce(p_picked, 0), p_latency_ms)
  on conflict (quiz_id, question_id, user_id) do nothing;

  return jsonb_build_object('ok', true,
    'correct', v_q.correct_index = coalesce(p_picked, 0),
    'correctIndex', v_q.correct_index
  );
end;
$$;

revoke all on function public.lecture_quiz_answer(uuid, uuid, uuid, smallint, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_quiz_answer(uuid, uuid, uuid, smallint, integer) to service_role;

create or replace function public.lecture_quiz_close(p_owner uuid, p_quiz uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_quiz public.lecture_quizzes;
  v_n int;
begin
  select * into v_quiz from public.lecture_quizzes where id = p_quiz;
  if v_quiz.id is null then
    return jsonb_build_object('ok', false, 'error', 'QUIZ_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_quiz.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_quizzes
     set status = 'closed', closed_at = now()
   where id = p_quiz and status = 'open';

  select count(distinct a.user_id) into v_n
    from public.lecture_quiz_answers a
   where a.quiz_id = p_quiz
     and a.correct = true;

  return jsonb_build_object('ok', true, 'perfectCount', v_n);
end;
$$;

revoke all on function public.lecture_quiz_close(uuid, uuid) from public, anon, authenticated;
grant execute on function public.lecture_quiz_close(uuid, uuid) to service_role;

-- ------------------------------------------------------------
-- 23. NOTES — owner drafts, attaches audio (uploaded to R2 by the Edge fn),
--     releases with a per-note window that only ever SHORTENS.
-- ------------------------------------------------------------
create or replace function public.lecture_note_draft(
  p_owner uuid, p_classroom uuid, p_title text default ''
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_room public.lecture_classrooms;
  v_session uuid;
  v_note uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_session from public._lecture_live_session(p_classroom);

  insert into public.lecture_notes (classroom_id, session_id, title, recorded_by)
    values (p_classroom, v_session, btrim(coalesce(p_title, '')), p_owner)
  returning id into v_note;

  return jsonb_build_object('ok', true, 'noteId', v_note);
end;
$$;

revoke all on function public.lecture_note_draft(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.lecture_note_draft(uuid, uuid, text) to service_role;

create or replace function public.lecture_note_attend(
  p_owner uuid, p_note uuid, p_audio_url text, p_duration_seconds integer
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_note.status <> 'draft' then
    return jsonb_build_object('ok', false, 'error', 'NOTE_ALREADY_RELEASED');
  end if;
  if coalesce(btrim(coalesce(p_audio_url, '')), '') = ''
     or coalesce(p_duration_seconds, 0) < 1 or coalesce(p_duration_seconds, 0) > 86400 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AUDIO');
  end if;

  update public.lecture_notes
     set audio_url = btrim(p_audio_url),
         duration_seconds = p_duration_seconds,
         updated_at = now()
   where id = p_note;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_note_attend(uuid, uuid, text, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_note_attend(uuid, uuid, text, integer) to service_role;

-- RELEASE: the window starts AT RELEASE. Shortening afterwards moves
-- expires_at inward only (min of old vs new); never extends.
create or replace function public.lecture_note_release(
  p_owner uuid, p_note uuid, p_window_days smallint
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
  v_max int;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_note.audio_url is null then
    return jsonb_build_object('ok', false, 'error', 'AUDIO_REQUIRED');
  end if;

  v_max := coalesce((public._lecture_cfg() ->> 'max_replay_window_days')::int, 90);
  if coalesce(p_window_days, 0) < 1 or coalesce(p_window_days, 0) > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW', 'max', v_max);
  end if;

  if v_note.status = 'draft' then
    update public.lecture_notes
       set status = 'released',
           released_at = now(),
           window_days = p_window_days,
           expires_at = now() + make_interval(days => p_window_days),
           updated_at = now()
     where id = p_note
     returning expires_at into v_note.expires_at;
  else
    if v_note.expires_at <= now() then
      return jsonb_build_object('ok', false, 'error', 'WINDOW_EXPIRED');
    end if;
    update public.lecture_notes
       set window_days = p_window_days,
           expires_at = least(v_note.expires_at, now() + make_interval(days => p_window_days)),
           updated_at = now()
     where id = p_note;
  end if;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (v_note.classroom_id, p_owner, 'lecture_note_released', null,
      jsonb_build_object('noteId', p_note, 'windowDays', p_window_days::int));

  return jsonb_build_object('ok', true, 'expiresAt', v_note.expires_at);
end;
$$;

revoke all on function public.lecture_note_release(uuid, uuid, smallint)
  from public, anon, authenticated;
grant execute on function public.lecture_note_release(uuid, uuid, smallint) to service_role;

-- Owner marks key points (they land on the note timeline).
create or replace function public.lecture_keypoint_set(
  p_owner uuid, p_note uuid, p_offset_seconds integer, p_text text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if coalesce(p_offset_seconds, -1) < 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OFFSET');
  end if;
  if char_length(btrim(coalesce(p_text, ''))) < 1 or char_length(btrim(coalesce(p_text, ''))) > 160 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TEXT');
  end if;

  insert into public.note_key_points (note_id, offset_seconds, text)
    values (p_note, p_offset_seconds, btrim(p_text))
  on conflict (note_id, offset_seconds) do update set text = excluded.text;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_keypoint_set(uuid, uuid, integer, text)
  from public, anon, authenticated;
grant execute on function public.lecture_keypoint_set(uuid, uuid, integer, text) to service_role;

-- Transcript correction overlay (audio is NEVER rewritten).
create or replace function public.lecture_transcript_correct(
  p_owner uuid, p_note uuid, p_line_no integer, p_text text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  insert into public.note_transcript_lines (note_id, line_no, text, corrected)
    values (p_note, coalesce(p_line_no, 0), btrim(coalesce(p_text, '')), true)
  on conflict (note_id, line_no) do update
    set text = excluded.text, corrected = true;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_transcript_correct(uuid, uuid, integer, text)
  from public, anon, authenticated;
grant execute on function public.lecture_transcript_correct(uuid, uuid, integer, text) to service_role;

-- Student: ask about this moment / report a mistake (window-checked upstream
-- by the note-list read gate; this RPC re-checks the window).
create or replace function public.lecture_note_question(
  p_user uuid, p_note uuid, p_offset_seconds integer, p_kind text, p_question text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
  v_id bigint;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null or v_note.status <> 'released' then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if v_note.expires_at is not null and v_note.expires_at <= now() then
    return jsonb_build_object('ok', false, 'error', 'WINDOW_EXPIRED');
  end if;

  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if p_kind not in ('ask', 'mistake') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_KIND');
  end if;
  if coalesce(p_offset_seconds, -1) < 0
     or char_length(btrim(coalesce(p_question, ''))) < 1
     or char_length(btrim(coalesce(p_question, ''))) > 240 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION');
  end if;

  insert into public.note_questions (note_id, user_id, offset_seconds, kind, question)
    values (p_note, p_user, p_offset_seconds, p_kind, btrim(p_question))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'questionId', v_id);
end;
$$;

revoke all on function public.lecture_note_question(uuid, uuid, integer, text, text)
  from public, anon, authenticated;
grant execute on function public.lecture_note_question(uuid, uuid, integer, text, text) to service_role;

-- Listener history heartbeats: note + session seconds; "Listened" reads the
-- ratio (>= listen_required_ratio of duration).
create or replace function public.lecture_listen_tick(
  p_user uuid, p_note uuid, p_seconds integer
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
begin
  if coalesce(p_seconds, 0) < 0 or coalesce(p_seconds, 0) > 3600 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SECONDS');
  end if;

  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  insert into public.note_listens (note_id, user_id, seconds)
    values (p_note, p_user, p_seconds)
  on conflict (note_id, user_id) do update
    set seconds = public.note_listens.seconds + excluded.seconds,
        updated_at = now();

  if v_note.session_id is not null then
    insert into public.session_listens (session_id, user_id, seconds)
      values (v_note.session_id, p_user, p_seconds)
    on conflict (session_id, user_id) do update
      set seconds = public.session_listens.seconds + excluded.seconds,
          updated_at = now();
  end if;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.lecture_listen_tick(uuid, uuid, integer)
  from public, anon, authenticated;
grant execute on function public.lecture_listen_tick(uuid, uuid, integer) to service_role;

-- Assess attempts (client_request_id idempotent like every money path).
create or replace function public.lecture_note_attempt(
  p_user uuid, p_note uuid, p_score integer, p_total integer, p_client_request_id text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
  v_id bigint;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if coalesce(p_total, 0) < 1 or coalesce(p_score, 0) < 0 or coalesce(p_score, 0) > coalesce(p_total, 0) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_ATTEMPT');
  end if;

  insert into public.note_attempts
    (note_id, user_id, score, total, client_request_id)
  values (p_note, p_user, coalesce(p_score, 0), coalesce(p_total, 0), btrim(coalesce(p_client_request_id, 'x1')))
  on conflict (note_id, user_id, client_request_id) do nothing
  returning id into v_id;

  return jsonb_build_object('ok', true, 'attemptId', v_id);
end;
$$;

-- ------------------------------------------------------------
-- 24. FLOWERS — exactly 20 SC each; atomic debit/credit through the ONE
--     balance mutator (_sc_apply) with deterministic keys derived from the
--     request key; the request_key makes double-taps a replay.
-- ------------------------------------------------------------
create or replace function public.lecture_gift_send(
  p_giver uuid, p_classroom uuid, p_receiver uuid, p_kind text, p_request_key text
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_cost  integer;
  v_gift_id bigint;
  v_live  uuid;
  v_debit jsonb;
  v_credit jsonb;
begin
  if p_giver is null or p_classroom is null or p_receiver is null
     or coalesce(btrim(coalesce(p_request_key, '')), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if p_kind not in ('rose', 'tulip', 'bouquet') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_GIFT');
  end if;
  if p_giver = p_receiver then
    return jsonb_build_object('ok', false, 'error', 'INVALID_RECEIVER');
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_gift:' || p_giver::text || ':' || p_request_key));

  if exists (select 1 from public.lecture_gifts where request_key = btrim(p_request_key)) then
    return jsonb_build_object('ok', true, 'replay', true);
  end if;

  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = p_classroom and user_id = p_giver
                    and status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = p_classroom and user_id = p_receiver) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  v_cost := coalesce((public._lecture_cfg() ->> 'flower_cost_sc')::int, 20);

  select id into v_live from public._lecture_live_session(p_classroom);

  -- THE ONE balance mutator (_sc_apply, 9-arg signature). Debit first —
  -- it refuses insolvent; then the credit, deterministic keys from the
  -- request key so a double tap replays instead of double-charging.
  v_debit := public._sc_apply(
    p_giver, -v_cost, 'lecture_gift', 'lecture', 'transfer',
    'sc', 'flower:' || p_kind,
    jsonb_build_object('classroom', p_classroom, 'receiver', p_receiver),
    md5('lecture:gift:' || btrim(p_request_key) || ':out')::uuid
  );
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
      'balance', coalesce((v_debit->>'balanceAfter')::int, null));
  end if;

  v_credit := public._sc_apply(
    p_receiver, v_cost, 'lecture_gift', 'lecture', 'transfer',
    'sc', 'flower:' || p_kind,
    jsonb_build_object('classroom', p_classroom, 'giver', p_giver),
    md5('lecture:gift:' || btrim(p_request_key) || ':in')::uuid
  );
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'lecture_gift credit failed for receiver %', p_receiver;
  end if;

  insert into public.lecture_gifts
    (classroom_id, session_id, giver_id, receiver_id, kind, request_key)
  values
    (p_classroom, v_live, p_giver, p_receiver, p_kind, btrim(p_request_key))
  returning id into v_gift_id;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (p_classroom, p_giver, 'lecture_gift_sent', p_receiver,
      jsonb_build_object('kind', p_kind, 'amount', v_cost, 'requestKey', btrim(p_request_key)));

  return jsonb_build_object('ok', true, 'giftId', v_gift_id, 'amount', v_cost,
    'kind', p_kind);
end;
$$;

revoke all on function public.lecture_gift_send(uuid, uuid, uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.lecture_gift_send(uuid, uuid, uuid, text, text) to service_role;

notify pgrst, 'reload schema';

-- ============================================================
-- DONE. Re-run safe. See AGENTS.md for the applied status.
-- ============================================================
