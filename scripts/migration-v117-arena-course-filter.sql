-- PAUSED - not the basis. The 1v1 bank is blitz_duel_questions. See docs/1v1/SALVAGE.md
BEGIN;

-- migration-v117-arena-course-filter.sql
-- Phase 2 / Task 1: add course filtering to arena match creation/queue/board.
-- Read-only audit evidence: docs/1v1/SECURITY-NOW.md (A1/D-SEC-03).
--
-- CONFIRMED column: public.questions.subject_id (text). The arena board previously
-- selected any exam_framework='NMCN' question, ignoring the client's selected course.
--
-- Course mapping (client keys from src/data/courses.js):
--   Pharmacology        -> subject_id IN ('Pharmacology','Pharmacology in Midwifery')
--   FON                 -> subject_id IN ('Foundation of Nursing','Fundamentals of Nursing')
--   Medsurg             -> subject_id IN ('Medical-Surgical Nursing IV','Medical Surgical','Medical-Surgical Nursing')
--   Anatomy             -> subject_id IN ('Applied Anatomy and Physiology','Anatomy & Physiology')
--   Reproductive Health -> subject_id IN ('Reproductive Health III','Reproductive Health Conditions','Reproductive Health and Maternity Nursing')
--
-- Compatibility: p_course defaults to NULL. NULL means legacy/unfiltered NMCN behavior
-- is NOT used; instead we return NO_QUESTIONS to avoid silently serving wrong-course data.
-- Callers must pass a supported course. Existing callers were updated in app code.
--
-- Idempotent: CREATE OR REPLACE. Safe to re-run.
-- TEST ONLY on second free Supabase project before any live apply.

create or replace function public._arena_course_subjects(p_course text)
returns text[]
language sql immutable parallel safe set search_path = public
as $$
  select case lower(trim(coalesce(p_course, '')))
    when 'pharmacology' then array['Pharmacology','Pharmacology in Midwifery']::text[]
    when 'fon' then array['Foundation of Nursing','Fundamentals of Nursing']::text[]
    when 'medsurg' then array['Medical-Surgical Nursing IV','Medical Surgical','Medical-Surgical Nursing']::text[]
    when 'anatomy' then array['Applied Anatomy and Physiology','Anatomy & Physiology']::text[]
    when 'reproductive health' then array['Reproductive Health III','Reproductive Health Conditions','Reproductive Health and Maternity Nursing']::text[]
    else null::text[]
  end;
$$;

revoke all on function public._arena_course_subjects(text) from public, anon, authenticated;
grant execute on function public._arena_course_subjects(text) to service_role;

create or replace function public._arena_board(p_count int default 40, p_course text default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_ids text[];
  v_subjects text[] := public._arena_course_subjects(p_course);
begin
  if v_subjects is null or array_length(v_subjects, 1) is null then
    return null;
  end if;

  v_ids := array(
    select z.id
    from (
      select c.id,
             c.diff_rank,
             (floor(random() * 1000000000))::int as sub_key,
             (floor(random() * 1000000000))::int as within_subject,
             row_number() over (partition by c.diff_rank order by c.id) as rn_by_diff
      from (
        select q.id,
               case lower(coalesce(q.difficulty, ''))
                 when 'easy' then 0
                 when 'moderate' then 1
                 when 'hard' then 2
                 when 'expert' then 3
                 else 0
               end as diff_rank
        from public.questions q
        where q.exam_framework = 'NMCN'
          and q.subject_id = any(v_subjects)
          and q.is_active
          and q.question_text is not null
          and q.correct_answer is not null
          and q.options is not null
          and jsonb_typeof(q.options) = 'array'
          and jsonb_array_length(q.options) >= 2
      ) c
    ) z
    left join (
      select t.fill_rank, t.want from (values (0, 8), (1, 12), (2, 12), (3, 8)) as t(fill_rank, want)
    ) t on t.fill_rank = z.diff_rank
    order by
      (case when z.rn_by_diff <= coalesce(t.want, 0) then 0 else 1 end),
      z.sub_key,
      z.within_subject
    limit p_count
  );

  if v_ids is null or array_length(v_ids, 1) < 4 then
    return null;
  end if;

  return (
    select coalesce(jsonb_agg(x.id::text order by x.ord), '[]'::jsonb)
    from unnest(v_ids) with ordinality as x(id, ord)
  );
end;
$$;

-- Preserve the v86 wrapper shape, add p_course as last arg with default null.
create or replace function public._arena_create_match_core(
  p_mode         text    default 'duel',
  p_stake        integer default 0,
  p_opponent_id  uuid    default null,
  p_bot          text    default null,
  p_practice     boolean default false,
  p_course       text    default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_count int;
  v_dur int;
  v_prof public.profiles%rowtype;
  v_opp_prof public.profiles%rowtype;
  v_m uuid;
  v_qids jsonb;
  v_questions jsonb;
  v_bot text := p_bot;
  v_opp uuid := p_opponent_id;
  v_practice boolean := coalesce(p_practice, false);
  v_stake int := coalesce(p_stake, 0);
  v_min int;
  v_existing uuid;
  v_res jsonb;
  v_status text;
  v_locks text[];
  v_lock text;
  v_course text := nullif(trim(coalesce(p_course,'')), '');
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  if v_course is null or public._arena_course_subjects(v_course) is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_COURSE');
  end if;

  v_rules := public._arena_rules();
  v_count := coalesce((v_rules ->> 'question_count')::int, 40);
  v_dur := coalesce((v_rules ->> 'duration_seconds')::int, 90);

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;

  if v_practice then
    if v_bot is null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_NEEDS_BOT');
    end if;
    if v_opp is not null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_IS_SOLO');
    end if;
    v_stake := 0;
  elsif v_bot is null and v_opp is null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_REQUIRED');
  elsif not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = v_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  v_min := greatest(v_stake, 5);
  if not v_practice and coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if v_bot is not null and v_bot not in ('house', 'apollo', 'zainab') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_BOT');
  elsif v_bot is not null then
    v_opp := null;
  elsif v_opp = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  perform public._arena_touch_presence(v_user);

  v_locks := array(
    select distinct unnest(
      array[v_user::text, coalesce(v_opp::text, v_user::text)]) order by 1);
  foreach v_lock in array v_locks loop
    perform pg_advisory_xact_lock(hashtext('arena_user:' || v_lock));
  end loop;

  if v_opp is not null then
    select * into v_opp_prof from public.profiles where id = v_opp;
    if v_opp_prof.id is null then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND');
    end if;
    if coalesce(v_opp_prof.smart_coins, 0) < v_min then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC',
                                'minCoins', v_min);
    end if;
  end if;

  select cm.id into v_existing
  from public.competitive_matches cm
  where cm.format = 'blitz'
    and cm.status in ('waiting', 'ready', 'active')
    and cm.stake = v_stake
    and cm.opponent_bot is not distinct from v_bot
    and cm.created_at > now() - interval '10 minutes'
    and ((cm.creator_id = v_user and cm.opponent_id is not distinct from v_opp)
      or (v_opp is not null and cm.creator_id = v_opp and cm.opponent_id = v_user))
  order by cm.created_at desc
  limit 1;

  if v_existing is not null then
    v_questions := public._cm_serve_questions(
      (select cm.question_ids from public.competitive_matches cm where cm.id = v_existing));
    if v_questions is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
    end if;
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', v_existing,
                              'status', (select cm.status from public.competitive_matches cm where cm.id = v_existing),
                              'format', 'blitz', 'stake', v_stake,
                              'practice', v_practice,
                              'opponentBot', v_bot, 'questionCount', v_count,
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                              'questions', v_questions);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;
  if v_opp is not null and public._arena_in_active_match(v_opp) is not null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY',
                              'matchId', public._arena_in_active_match(v_opp));
  end if;

  v_qids := public._arena_board(v_count, v_course);
  if v_qids is null then
    return jsonb_build_object('ok', false, 'error', 'NO_QUESTIONS');
  end if;
  v_questions := public._cm_serve_questions(v_qids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_m := gen_random_uuid();
  v_status := case when v_bot is not null then 'ready' else 'waiting' end;

  begin
    insert into public.competitive_matches
      (id, match_type, stake, status, framework, format,
       creator_id, opponent_id, opponent_bot, question_ids, question_count,
       creator_ready, opponent_ready, ready_at, duration_seconds,
       wager_creator_held, wager_opponent_held, escrow_amount,
       last_seen_creator_at, last_seen_opponent_at)
    values
      (v_m, 'duel', v_stake, v_status, 'NMCN', 'blitz',
       v_user, v_opp, v_bot, v_qids, jsonb_array_length(v_qids),
       true, (v_bot is not null), (case when v_bot is not null then now() else null end),
       v_dur,
       (v_stake = 0), (v_stake > 0 and v_opp is not null), 0,
       now(), (case when v_opp is not null then now() else null end));

    if v_stake > 0 then
      v_res := public._arena_hold(v_m, v_user, v_stake);
      if not coalesce((v_res ->> 'ok')::boolean, false) then
        raise exception 'ESCROW_CREATOR_FAILED' using errcode = 'P0001';
      end if;

      if v_opp is not null then
        v_res := public._arena_hold(v_m, v_opp, v_stake);
        if not coalesce((v_res ->> 'ok')::boolean, false) then
          raise exception 'ESCROW_OPPONENT_FAILED' using errcode = 'P0001';
        end if;
      end if;
    end if;

    update public.competitive_matches
       set wager_creator_held = (v_stake > 0),
           wager_opponent_held = (v_stake > 0 and v_opp is not null),
           escrow_amount = v_stake * (case when v_opp is not null then 2 else 1 end)
     where id = v_m;
  exception when others then
    return jsonb_build_object(
      'ok', false, 'error', 'ESCROW_FAILED',
      'detail', case when sqlerrm like '%ESCROW_OPPONENT%' then 'OPPONENT_INSUFFICIENT_SC'
                     else 'INSUFFICIENT_SC' end,
      'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end;

  perform public._arena_log(v_m, v_user, 'created', jsonb_build_object(
    'stake', v_stake, 'bot', v_bot, 'opponent', v_opp, 'practice', v_practice,
    'escrow', v_stake * (case when v_opp is not null then 2 else 1 end), 'course', v_course));

  delete from public.arena_queue where user_id in (v_user, v_opp);

  return jsonb_build_object('ok', true, 'replay', false, 'matchId', v_m,
                            'status', v_status, 'format', 'blitz',
                            'stake', v_stake, 'practice', v_practice,
                            'opponentBot', v_bot,
                            'durationSeconds', v_dur,
                            'escrowed', v_stake * (case when v_opp is not null then 2 else 1 end),
                            'questionCount', jsonb_array_length(v_qids),
                            'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                            'course', v_course,
                            'questions', v_questions);
end;
$$;

-- v86 kept the public wrapper thin. Recreate it with p_course.
create or replace function public.arena_create_match(
  p_mode         text    default 'duel',
  p_stake        integer default 0,
  p_opponent_id  uuid    default null,
  p_bot          text    default null,
  p_practice     boolean default false,
  p_course       text    default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_core jsonb;
  v_bot text := p_bot;
  v_stake integer := coalesce(p_stake, 0);
  v_practice boolean := coalesce(p_practice, false);
  v_course text := nullif(trim(coalesce(p_course,'')), '');
begin
  if v_bot is not null then
    v_practice := true;
    v_stake := 0;
  end if;

  v_core := public._arena_create_match_core(p_mode, v_stake, p_opponent_id, v_bot, v_practice, v_course);

  if coalesce((v_core ->> 'ok')::boolean, false)
     and (v_core ->> 'matchId') is not null
     and v_bot is not null then
    update public.competitive_matches
       set bot_will_win = (random() < public._arena_bot_win_prob(v_bot))
     where id = (v_core ->> 'matchId')::uuid
       and bot_will_win is null;
  end if;

  return v_core;
end;
$$;

create or replace function public.arena_enqueue(
  p_mode text default 'duel',
  p_stake integer default 0,
  p_format text default 'blitz',
  p_course text default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_prof public.profiles%rowtype;
  v_lock text;
  v_partner record;
  v_res jsonb;
  v_min int;
  v_course text := nullif(trim(coalesce(p_course,'')), '');
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  if v_course is null or public._arena_course_subjects(v_course) is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_COURSE');
  end if;

  v_rules := public._arena_rules();
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;
  if p_format <> 'blitz' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_FORMAT_LOCKED');
  end if;
  if not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = p_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  v_min := greatest(p_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;

  -- Lock by mode/stake/course so only same-course players pair.
  v_lock := 'arena_queue:' || p_mode || ':' || p_stake::text || ':' || md5(v_course);
  perform pg_advisory_xact_lock(hashtext(v_lock));

  select q.user_id into v_partner
  from public.arena_queue q
  join public.profiles p on p.id = q.user_id
  where q.user_id <> v_user
    and q.mode = p_mode
    and q.stake = p_stake
    and q.format = 'blitz'
    and q.course = v_course
    and coalesce(p.smart_coins, 0) >= v_min
    and public._arena_in_active_match(q.user_id) is null
  order by q.created_at asc
  limit 1;

  if v_partner is null then
    insert into public.arena_queue (user_id, mode, stake, format, course)
    values (v_user, p_mode, p_stake, 'blitz', v_course)
    on conflict (user_id) do update
      set created_at = now(), mode = excluded.mode,
          stake = excluded.stake, format = excluded.format, course = excluded.course;
    return jsonb_build_object('ok', true, 'queued', true, 'stake', p_stake,
                              'minCoins', v_min,
                              'course', v_course,
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  delete from public.arena_queue where user_id in (v_user, v_partner.user_id);

  v_res := public.arena_create_match('duel', p_stake, v_partner.user_id, null, false, v_course);
  if not coalesce((v_res ->> 'ok')::boolean, false) then
    insert into public.arena_queue (user_id, mode, stake, format, course)
    values (v_partner.user_id, p_mode, p_stake, 'blitz', v_course)
    on conflict (user_id) do nothing;
    return v_res;
  end if;

  perform public._arena_log((v_res ->> 'matchId')::uuid, v_user, 'queued_match'::text,
    jsonb_build_object('partner', v_partner.user_id, 'stake', p_stake, 'course', v_course));

  return v_res;
end;
$$;

-- arena_queue needs a course column for same-course pairing. Nullable for old rows.
alter table public.arena_queue add column if not exists course text;
create index if not exists arena_queue_mode_stake_course_idx
  on public.arena_queue (mode, stake, format, course, created_at);

-- Replace old signatures to avoid overload ambiguity/PGRST203.
-- Old callers without course will hit INVALID_COURSE (safe: no wrong-course data).
drop function if exists public.arena_enqueue(text, integer, text);
drop function if exists public.arena_create_match(text, integer, uuid, text, boolean);

-- Recreate canonical signatures with p_course default null (last arg).
-- (Functions above already created; these CREATE OR REPLACE statements are idempotent
-- if run as whole file, but we ensure old signatures are gone.)
-- Note: CREATE OR REPLACE above created 4-arg/6-arg overloads alongside old ones in-session;
-- dropping old signatures leaves the new ones.

grant execute on function public.arena_create_match(text, integer, uuid, text, boolean, text) to anon, authenticated, service_role;
grant execute on function public.arena_enqueue(text, integer, text, text) to anon, authenticated, service_role;


-- INVITES: arena_invite_respond currently calls arena_create_match without course.
-- To avoid INVALID_COURSE, invites must carry course. This draft adds arena_invites.course
-- and updates invite functions. REVIEW CAREFULLY before test apply.

alter table public.arena_invites add column if not exists course text;

create or replace function public.arena_invite(p_to_user uuid, p_stake integer default 2, p_course text default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_to uuid := p_to_user;
  v_stake int := coalesce(p_stake, 2);
  v_course text := nullif(trim(coalesce(p_course,'')), '');
  v_rules jsonb; v_min int; v_prof public.profiles%rowtype; v_inv bigint;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;
  if v_to is null or v_to = v_user then return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT'); end if;
  if v_course is null or public._arena_course_subjects(v_course) is null then return jsonb_build_object('ok', false, 'error', 'INVALID_COURSE'); end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);
  v_rules := public._arena_rules();
  if not exists (select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t where t::int = v_stake) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;
  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then return jsonb_build_object('ok', false, 'error', 'NO_PROFILE'); end if;
  v_min := greatest(v_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC', 'balance', coalesce(v_prof.smart_coins,0), 'minCoins', v_min); end if;
  if public._arena_in_active_match(v_user) is not null then return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH', 'matchId', public._arena_in_active_match(v_user)); end if;
  insert into public.arena_invites (from_user, to_user, stake, status, course)
  values (v_user, v_to, v_stake, 'pending', v_course)
  returning id into v_inv;
  perform public._arena_log(null, v_user, 'invite_sent', jsonb_build_object('inviteId', v_inv, 'to', v_to, 'stake', v_stake, 'course', v_course));
  return jsonb_build_object('ok', true, 'inviteId', v_inv, 'stake', v_stake, 'course', v_course);
end; $$;

-- Backward-compatible 2-arg invite (rejects without course)
create or replace function public.arena_invite(p_to_user uuid, p_stake integer)
returns jsonb language plpgsql security definer set search_path = public as $
begin
  -- B2: course required. Legacy 2-arg call rejected.
  return jsonb_build_object('ok', false, 'error', 'INVALID_COURSE');
end; $;

-- Update arena_invite_respond to pass course. This replaces existing def; review against live def before test.
create or replace function public.arena_invite_respond(p_invite_id bigint, p_accept boolean default true)
returns jsonb language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
  v_window int;
  v_res jsonb;
  v_course text;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id for update;
  if v_inv.id is null or v_inv.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  if v_inv.to_user is null or v_inv.to_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  if v_inv.created_at < now() - make_interval(secs => v_window) then
    update public.arena_invites set status = 'expired', responded_at = now() where id = p_invite_id;
    return jsonb_build_object('ok', false, 'error', 'INVITE_EXPIRED');
  end if;

  if not p_accept then
    update public.arena_invites set status = 'declined', responded_at = now() where id = p_invite_id;
    return jsonb_build_object('ok', true, 'declined', true);
  end if;

  -- Challenge course rule: match plays in challenger's stored course only.
  -- Never accept a course from client.
  v_course := nullif(trim(coalesce(v_inv.course, '')), '');
  if public._arena_course_subjects(v_course) is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_COURSE');
  end if;

  v_res := public.arena_create_match(
    p_mode        => 'duel',
    p_stake       => v_inv.stake,
    p_opponent_id => v_inv.from_user,
    p_bot         => null,
    p_practice    => false,
    p_course      => v_course);

  if coalesce((v_res ->> 'ok')::boolean, false) is not true then
    if (v_res ->> 'error') = 'NO_QUESTIONS' then
      -- Leave invite pending per B2.
      return jsonb_build_object('ok', false, 'error', 'NO_QUESTIONS', 'course', v_course);
    end if;
    if v_res ->> 'error' in ('OPPONENT_INSUFFICIENT_SC', 'OPPONENT_NOT_ACTIVATED',
                             'OPPONENT_NOT_FOUND', 'INVALID_STAKE') then
      update public.arena_invites set status = 'declined', responded_at = now() where id = p_invite_id;
      return jsonb_build_object('ok', false, 'error', v_res ->> 'error',
                                'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
    end if;
    return jsonb_build_object('ok', false, 'error', coalesce(v_res ->> 'error', 'INVITE_FAILED'), 'detail', v_res);
  end if;

  update public.arena_invites
     set status = 'accepted', responded_at = now(), match_id = (v_res ->> 'matchId')::uuid
   where id = p_invite_id;

  return v_res || jsonb_build_object('ok', true, 'inviteId', p_invite_id, 'course', v_course);
end;
$$;

grant execute on function public.arena_invite(uuid, integer, text) to anon, authenticated, service_role;
grant execute on function public.arena_invite(uuid, integer) to anon, authenticated, service_role;
grant execute on function public.arena_invite_respond(bigint, boolean) to anon, authenticated, service_role;



-- B2: invite signatures/grants - challenger's course stored; respond never takes course.
DROP FUNCTION IF EXISTS public.arena_invite(uuid, integer);
DROP FUNCTION IF EXISTS public.arena_invite_respond(bigint, boolean);
-- invite list/ready/cancel signatures unchanged; list will be replaced below to include course.

create or replace function public.arena_invites_list()
returns jsonb language plpgsql security definer set search_path = public
as $
declare
  v_user uuid := auth.uid();
  v_window int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  perform public._arena_touch_presence(v_user);

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);

  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window)
     and (from_user = v_user or to_user = v_user);

  return jsonb_build_object(
    'ok', true,
    'windowSeconds', v_window,
    'incoming', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'course', i.course,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', false) as obj
            from (
              select i.id, i.stake, i.course, i.created_at, i.from_user as other_user
                from public.arena_invites i
               where i.to_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'outgoing', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'course', i.course,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', true) as obj
            from (
              select i.id, i.stake, i.course, i.created_at, i.to_user as other_user
                from public.arena_invites i
               where i.from_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'ready', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'matchId', i.match_id,
                   'stake', i.stake,
                   'course', i.course,
                   'acceptedAt', i.responded_at,
                   'userId', i.to_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, i.to_user)
                                then public._person_name(i.to_user, 'real')
                              else public._person_name(i.to_user, 'pseudonym')
                            end) as obj
            from (
              select i.id, i.match_id, i.stake, i.course, i.responded_at, i.to_user
                from public.arena_invites i
               where i.from_user = v_user
                 and i.status = 'accepted'
                 and i.match_id is not null
                 and i.joined_at is null
                 and i.responded_at > now() - interval '10 minutes'
               order by i.responded_at asc
            ) i
        ) t
    ), '[]'::jsonb)
  );
end;
$;

-- Round 3 hardening: grants (match live: authenticated/service_role EXECUTE; no anon/public)
REVOKE ALL ON FUNCTION public._arena_course_subjects(text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public._arena_course_subjects(text) FROM anon;
REVOKE ALL ON FUNCTION public._arena_course_subjects(text) FROM authenticated;
GRANT EXECUTE ON FUNCTION public._arena_course_subjects(text) TO service_role;

REVOKE ALL ON FUNCTION public._arena_board(int, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public._arena_board(int, text) FROM anon;
GRANT EXECUTE ON FUNCTION public._arena_board(int, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public._arena_board(int, text) TO service_role;

REVOKE ALL ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) FROM anon;
GRANT EXECUTE ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) TO service_role;

REVOKE ALL ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) TO service_role;

REVOKE ALL ON FUNCTION public.arena_enqueue(text, integer, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.arena_enqueue(text, integer, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.arena_enqueue(text, integer, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.arena_enqueue(text, integer, text, text) TO service_role;

-- Preserve live grants for invite functions if v117 recreated them (same live signatures).
REVOKE ALL ON FUNCTION public.arena_invite(uuid, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.arena_invite(uuid, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.arena_invite(uuid, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.arena_invite(uuid, integer) TO service_role;

REVOKE ALL ON FUNCTION public.arena_invite_respond(bigint, boolean) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.arena_invite_respond(bigint, boolean) FROM anon;
GRANT EXECUTE ON FUNCTION public.arena_invite_respond(bigint, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.arena_invite_respond(bigint, boolean) TO service_role;

DO $
declare
  v_bad int := 0;
  v_name text;
  v_n int;
begin
  foreach v_name in array array['_arena_board','_arena_create_match_core','arena_create_match','arena_enqueue'] loop
    select count(*) into v_n
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname=v_name;
    if v_n <> 1 then
      raise exception 'v117 postcheck: % has % overloads, expected 1', v_name, v_n;
    end if;
    if exists (
      select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
      where n.nspname='public' and p.proname=v_name
        and has_function_privilege('anon', p.oid, 'EXECUTE')
    ) then
      raise exception 'v117 postcheck: anon can execute %', v_name;
    end if;
  end loop;
end $;

COMMIT;
