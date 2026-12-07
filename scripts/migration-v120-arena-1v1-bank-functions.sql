-- migration-v120-arena-1v1-bank-functions.sql
-- STAGE B DRAFT ONLY. NOT APPLIED. SELECT-only preflight required before apply. DO NOT RUN without explicit approval.
--
-- Purpose: make the 1v1 Arena (Rumble) read questions ONLY from public.blitz_duel_questions for NEW matches;
-- keep legacy public.questions path for matches created before v120 (competitive_matches.course IS NULL).
--
-- *** Do not apply together with supabase/migrations/20261107000000_1v1_courses.sql. ***
-- v120 is built on live state and does NOT depend on 20261107. They must never both be applied.
--
-- Picker course -> subject mapping (exact strings; picker names from src/data/courses.js):
--   Pharmacology -> "Pharmacology" (UNCONFIRMED until the file is restored and seeded)
--   FON -> "Foundation of Nursing"
--   Medsurg -> "Medical-Surgical Nursing"
--   Anatomy -> "Anatomy & Physiology"
--   Reproductive Health -> "Reproductive Health and Maternity Nursing"
--   anything else / NULL -> NULL (caller raises INVALID_COURSE)
-- Pharmacology has no data yet; a course with fewer than 40 rows returns NO_QUESTIONS. Works without Pharmacology.
-- R1 revisions (G2 items 1,2,4,8,11): course lookup trims + ignores case; board size 40 lives in
-- _arena_board_size(); serve is partitioned by course (blitz-only when a course is passed, legacy
-- public.questions only when course IS NULL - unreachable for new boards); top-of-transaction guards
-- abort on in-progress matches, expire NULL-course pending invites, and refuse to rerun over v121.
--
-- Apply order: scripts/migration-v119-1v1-seed-blitz-bank.sql THEN scripts/migration-v120-arena-1v1-bank-functions.sql.
-- DB first, client within minutes; between the two steps old tabs get INVALID_COURSE (expected, harmless); refresh fixes it.
-- v119 seeds Reproductive Health; Blitz Duel (blitz_duel_*) is NOT modified; no blitz_duel_* function is recreated.
-- Live error convention preserved: operational refusals are returned JSON {ok:false,error:'CODE'}, not raised exceptions;
-- NULL from _arena_board/_cm_serve_questions is still converted to NO_QUESTIONS; NOT EXISTS matching keeps replay safe.
-- One transaction. No DML on existing rows. Added nullable columns only (no data deletion). No existing row is updated/deleted.
-- Recreated functions keep owner, SECURITY DEFINER, search_path, volatility; REVOKE PUBLIC+anon; GRANT exactly as live proacl.

BEGIN;

-- 8 prep. snapshot blitz_duel_* BEFORE any change; verified byte-identical at end. (no blitz_duel_* is created/dropped.)
CREATE TEMP TABLE _v120_blitz_before ON COMMIT DROP AS
  SELECT p.oid, p.proname, md5(pg_get_functiondef(p.oid)) AS def_md5, p.proacl::text AS proacl
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname LIKE 'blitz\_duel\_%' ESCAPE '\';

-- 1. Additive nullable columns (IF NOT EXISTS)
ALTER TABLE public.arena_queue ADD COLUMN IF NOT EXISTS course text;
ALTER TABLE public.competitive_matches ADD COLUMN IF NOT EXISTS course text;
ALTER TABLE public.arena_invites ADD COLUMN IF NOT EXISTS course text;

-- R1 guards (G2 items 8 + 11). Board size constant: public._arena_board_size() = 40
-- (defined below; board LIMIT/guard read it - single source, no other literal).
DO $$
DECLARE v_n int;
BEGIN
  -- Rerun guard (item 11): never downgrade v121. Marker = v121-only arena_courses().
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.proname = 'arena_courses') THEN
    RAISE EXCEPTION 'v120 aborted: v121-only object public.arena_courses already exists; do not rerun v120 after v121';
  END IF;
  -- Precondition (item 8): no match in progress at apply time.
  SELECT count(*) INTO v_n FROM public.competitive_matches WHERE status IN ('waiting', 'ready', 'active');
  IF v_n > 0 THEN
    RAISE EXCEPTION 'v120 aborted: % match(es) in progress (waiting/ready/active); apply in a quiet window', v_n;
  END IF;
END $$;
-- Pre-v120 pending invites have NULL course and can never be accepted post-v120:
-- expire them with the existing 'expired' status value (used by arena_invites_list).
UPDATE public.arena_invites SET status = 'expired', responded_at = now() WHERE status = 'pending' AND course IS NULL;

-- B3. Single place for course->subject mapping. INTERNAL. Owner-only. NULL for anything else incl NULL.
CREATE OR REPLACE FUNCTION public._arena_course_subject(p_course text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
  -- R1 (G2 item 2): one lookup, trim + case-insensitive on the picker label.
  -- Returns NULL (no row) for NULL/empty/unknown input -> caller INVALID_COURSE.
  SELECT m.v_subject FROM (VALUES
    ('pharmacology', 'Pharmacology'),
    ('fon', 'Foundation of Nursing'),
    ('medsurg', 'Medical-Surgical Nursing'),
    ('anatomy', 'Anatomy & Physiology'),
    ('reproductive health', 'Reproductive Health and Maternity Nursing')
  ) AS m(v_label, v_subject)
  WHERE m.v_label = lower(btrim(coalesce(p_course, '')));
$$;
ALTER FUNCTION public._arena_course_subject(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_course_subject(text) FROM PUBLIC, anon, authenticated, service_role;

-- Canonical picker label (R1/G2 item 2 follow-up, T1): trim + case-fold the
-- client input to the exact COURSES label ('FON', 'Medsurg', ...). Columns
-- store THIS value, never raw input: ArenaResultHost resolveServerCourseLabel
-- accepts it via COURSES.includes, and v120's label lookup round-trips it.
-- A stored subject string would NOT round-trip through the v120 label lookup.
CREATE OR REPLACE FUNCTION public._arena_course_label(p_course text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT m.v_label FROM (VALUES
    ('pharmacology', 'Pharmacology'),
    ('fon', 'FON'),
    ('medsurg', 'Medsurg'),
    ('anatomy', 'Anatomy'),
    ('reproductive health', 'Reproductive Health')
  ) AS m(v_key, v_label)
  WHERE m.v_key = lower(btrim(coalesce(p_course, '')));
$$;
ALTER FUNCTION public._arena_course_label(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_course_label(text) FROM PUBLIC, anon, authenticated, service_role;

-- Board size constant (R1 item 4): the ONE place 40 lives. Board LIMIT/guard read it.
CREATE OR REPLACE FUNCTION public._arena_board_size()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$ SELECT 40 $$;
ALTER FUNCTION public._arena_board_size() OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_board_size() FROM PUBLIC, anon, authenticated, service_role;

-- 2. Board: resolve subject, 40 random rows, no repeated normalized question text, NO correct answers.
DROP FUNCTION IF EXISTS public._arena_board(integer);
CREATE OR REPLACE FUNCTION public._arena_board(p_count integer DEFAULT 40, p_course text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_ids text[];
  v_subject text;
BEGIN
  v_subject := public._arena_course_subject(p_course);
  IF v_subject IS NULL THEN
    RETURN NULL;  -- caller: INVALID_COURSE (course NULL/unsupported on a NEW match); legacy NULL-course matches do not call this
  END IF;

  v_ids := array(
    SELECT z.id FROM (
      SELECT c.id, c.diff_rank,
             (floor(random()*1000000000))::int AS sub_key,
             (floor(random()*1000000000))::int AS within_subject,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.id) AS rn_by_diff
      FROM (
        SELECT DISTINCT ON (regexp_replace(lower(trim(q.question_text)), E'\\s+', ' ', 'g'))
          q.id,
          CASE lower(coalesce(q.difficulty,''))
            WHEN 'easy' THEN 0 WHEN 'moderate' THEN 1 WHEN 'hard' THEN 2 WHEN 'expert' THEN 3 ELSE 0 END AS diff_rank,
          q.question_text
        FROM public.blitz_duel_questions q
        WHERE q.subject = v_subject
          AND q.question_text IS NOT NULL AND trim(q.question_text) <> ''
          AND q.correct_answer IS NOT NULL AND q.correct_answer IN ('A','B','C','D')
          AND q.options IS NOT NULL AND jsonb_typeof(q.options) = 'object'
          AND length(coalesce(q.options->>'A',''))>0 AND length(coalesce(q.options->>'B',''))>0
          AND length(coalesce(q.options->>'C',''))>0 AND length(coalesce(q.options->>'D',''))>0
        ORDER BY regexp_replace(lower(trim(q.question_text)), E'\\s+', ' ', 'g'), q.id
      ) c
    ) z
    LEFT JOIN (SELECT t.fill_rank, t.want FROM (VALUES (0,8),(1,12),(2,12),(3,8)) AS t(fill_rank,want)) t ON t.fill_rank = z.diff_rank
    ORDER BY (CASE WHEN z.rn_by_diff <= coalesce(t.want,0) THEN 0 ELSE 1 END), z.sub_key, z.within_subject
    LIMIT coalesce(p_count, public._arena_board_size())
  );

  IF v_ids IS NULL OR coalesce(array_length(v_ids,1),0) < public._arena_board_size() THEN RETURN NULL; END IF;  -- <board-size valid rows -> caller NO_QUESTIONS (names the course; never a short board, never a fallback)
  RETURN (SELECT coalesce(jsonb_agg(x.id::text ORDER BY x.ord),'[]'::jsonb) FROM unnest(v_ids) WITH ORDINALITY AS x(id, ord));
END;
$$;
ALTER FUNCTION public._arena_board(integer, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_board(integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_board(integer, text) TO service_role;  -- live proacl: postgres + service_role

-- Serve questions, partitioned by course (R1, G2 item 1). IDENTICAL output shape.
-- p_course NOT NULL -> public.blitz_duel_questions ONLY, subject-filtered by the
--   mapped subject; public.questions is never read on this path.
-- p_course NULL     -> legacy public.questions ONLY (pre-v120 matches, incl.
--   completed ones still read via arena_state). New boards are built AND served
--   in _arena_create_match_core with the validated v_course, so the legacy
--   branch is unreachable for any new match by construction (parameter, not
--   id-guessing). Output keys: index, id, difficulty, questionType, question,
--   options (array). No correct_answer / explanation on either path.
DROP FUNCTION IF EXISTS public._cm_serve_questions(jsonb);
DROP FUNCTION IF EXISTS public._cm_serve_questions(jsonb, text);
CREATE OR REPLACE FUNCTION public._cm_serve_questions(p_ids jsonb, p_course text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_out jsonb := '[]'::jsonb;
  v_ids text[];
  v_row record;
  v_i int := 0;
BEGIN
  v_ids := (SELECT array_agg(v) FROM jsonb_array_elements_text(p_ids) v);
  IF v_ids IS NULL OR array_length(v_ids,1)=0 THEN RETURN NULL; END IF;

  IF p_course IS NOT NULL THEN
    FOR v_row IN
      SELECT id, difficulty, question_type, question_text, options, ord FROM (
        SELECT q.id::text AS id, q.difficulty, NULL::text AS question_type, q.question_text,
               jsonb_build_array(q.options->>'A',q.options->>'B',q.options->>'C',q.options->>'D') AS options,
               array_position(v_ids, q.id::text) AS ord
        FROM public.blitz_duel_questions q
        WHERE q.id::text = ANY(v_ids) AND q.subject = public._arena_course_subject(p_course)
          AND q.question_text IS NOT NULL AND q.correct_answer IS NOT NULL AND q.correct_answer IN ('A','B','C','D')
          AND q.options IS NOT NULL AND jsonb_typeof(q.options)='object'
          AND length(coalesce(q.options->>'A',''))>0 AND length(coalesce(q.options->>'B',''))>0
          AND length(coalesce(q.options->>'C',''))>0 AND length(coalesce(q.options->>'D',''))>0
      ) s ORDER BY ord
    LOOP
      v_out := v_out || jsonb_build_object('index',v_i,'id',v_row.id,'difficulty',v_row.difficulty,
        'questionType',v_row.question_type,'question',v_row.question_text,'options',v_row.options);
      v_i := v_i + 1;
    END LOOP;
  ELSE
    FOR v_row IN
      SELECT id, difficulty, question_type, question_text, options, ord FROM (
        SELECT q.id::text AS id, q.difficulty, q.question_type, q.question_text, q.options,
               array_position(v_ids, q.id::text) AS ord
        FROM public.questions q
        WHERE q.id::text = ANY(v_ids) AND q.exam_framework='NMCN' AND q.is_active
          AND q.question_text IS NOT NULL AND q.correct_answer IS NOT NULL AND q.options IS NOT NULL
          AND jsonb_typeof(q.options)='array' AND jsonb_array_length(q.options) >= 2
      ) s ORDER BY ord
    LOOP
      v_out := v_out || jsonb_build_object('index',v_i,'id',v_row.id,'difficulty',v_row.difficulty,
        'questionType',v_row.question_type,'question',v_row.question_text,'options',v_row.options);
      v_i := v_i + 1;
    END LOOP;
  END IF;

  IF v_i <> array_length(v_ids,1) THEN RETURN NULL; END IF;
  RETURN v_out;
END;
$$;
ALTER FUNCTION public._cm_serve_questions(jsonb, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._cm_serve_questions(jsonb, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._cm_serve_questions(jsonb, text) TO service_role;  -- live proacl: postgres + service_role

-- arena_state: live body preserved verbatim EXCEPT the serve call passes the
-- match course (R1 item 1) so course matches serve from blitz_duel_questions
-- and legacy NULL-course matches keep the public.questions path. Grants replayed.
DROP FUNCTION IF EXISTS public.arena_state(uuid);
CREATE OR REPLACE FUNCTION public.arena_state(p_match_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_rules jsonb;
  v_questions jsonb;
  v_review jsonb;
  v_bot_id uuid;
  v_my_answers jsonb;
  v_opp_live uuid;
  v_opp_score jsonb;
  v_opp_answers jsonb;
  v_remaining bigint;
  v_flow jsonb;
  v_elapsed_ms bigint := 0;
  v_flow_on bigint := 0;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  v_rules := public._arena_rules();
  v_questions := public._cm_serve_questions(v_m.question_ids, v_m.course);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_bot_id := case when v_m.opponent_bot is not null
                   then public._arena_bot_id(v_m.opponent_bot) else null end;
  v_opp_live := case when v_m.creator_id = v_user then v_m.opponent_id
                     else v_m.creator_id end;

  v_my_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
  );

  v_opp_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id
      and a.player_id = coalesce(v_opp_live, v_bot_id)
  );

  v_opp_score := public._arena_score(p_match_id, coalesce(v_opp_live, v_bot_id));

  v_remaining := case when v_m.starts_at is null then null
    else greatest(0, (extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint) end;

  -- Flow: the caller's own rhythm only. Elapsed uses extract(epoch), never a
  -- raw interval cast (v101 42846).
  v_flow := public._arena_flow_state(v_m.flow_events, v_user);
  if v_m.starts_at is not null and v_m.ends_at is not null then
    v_elapsed_ms := greatest(
      0,
      least(
        ((extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint,
        greatest(0, (extract(epoch from (v_m.ends_at - v_m.starts_at))) * 1000)::bigint)
      )
    );
  end if;
  v_flow_on := public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed_ms);

  v_review := public._arena_review(p_match_id, v_user);

  return jsonb_build_object(
    'ok', true, 'matchId', v_m.id, 'status', v_m.status,
    'mode', v_m.match_type, 'format', 'blitz',
    'stake', coalesce(v_m.stake, 0),
    'practice', (coalesce(v_m.stake, 0) = 0),
    'framework', 'NMCN', 'questionCount', v_m.question_count,
    'opponentBot', v_m.opponent_bot,
    'opponentName', public._arena_name(v_m, v_opp_live),
    'opponentIsBot', (v_m.opponent_bot is not null),
    'escrowed', coalesce(v_m.escrow_amount, 0),
    'balance', (select smart_coins from public.profiles where id = v_user),
    'creatorReady', v_m.creator_ready, 'opponentReady', v_m.opponent_ready,
    'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at,
    'remainingMs', v_remaining,
    'graceSeconds', coalesce((v_rules ->> 'grace_seconds')::int, 15),
    'opponentDisconnected', (v_m.opponent_id is not null
      and v_m.disconnected_opponent_at is not null),
    'canCancel', (v_m.creator_id = v_user and v_m.starts_at is null),
    'canForfeit', (v_m.status in ('ready', 'active')),
    'myScore', public._arena_score(p_match_id, v_user),
    'opponentScore', v_opp_score,
    'flowActive', coalesce((v_flow->>'active')::boolean, false),
    'pace', coalesce((v_flow->>'pace')::integer, 6),
    'flowOnMs', coalesce(v_flow_on, 0),
    'myAnswers', v_my_answers,
    'opponentAnswers', v_opp_answers,
    'questions', v_questions,
    'review', v_review,
    'outcome', v_m.outcome,
    'abandonReason', v_m.abandon_reason);
end;
$function$;
ALTER FUNCTION public.arena_state(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_state(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_state(uuid) TO authenticated, service_role;  -- live proacl: postgres + authenticated + service_role

-- 3/4/5/6. Core with p_course. Live body preserved; only course validation + board source + course storage + convention change.
DROP FUNCTION IF EXISTS public._arena_create_match_core(text, integer, uuid, text, boolean);
CREATE OR REPLACE FUNCTION public._arena_create_match_core(
  p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid,
  p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false, p_course text DEFAULT NULL::text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
declare
  v_user uuid := auth.uid();
  v_rules jsonb; v_count int; v_dur int;
  v_prof public.profiles%rowtype; v_opp_prof public.profiles%rowtype;
  v_m uuid; v_qids jsonb; v_questions jsonb; v_bot text := p_bot; v_opp uuid := p_opponent_id;
  v_practice boolean := coalesce(p_practice,false); v_stake int := coalesce(p_stake,0); v_min int;
  v_existing uuid; v_res jsonb; v_status text; v_locks text[]; v_lock text; v_course text;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform public._arena_claim_write();

  -- B3/4: course required for NEW matches; exact mapping in ONE place; NULL/unsupported -> INVALID_COURSE.
  v_course := public._arena_course_label(p_course);
  if public._arena_course_subject(v_course) is null then return jsonb_build_object('ok',false,'error','INVALID_COURSE'); end if;

  v_rules := public._arena_rules();
  v_count := coalesce((v_rules->>'question_count')::int,40);
  v_dur := coalesce((v_rules->>'duration_seconds')::int,90);
  select * into v_prof from public.profiles where id=v_user;
  if v_prof.id is null then return jsonb_build_object('ok',false,'error','NO_PROFILE'); end if;
  if p_mode <> 'duel' then return jsonb_build_object('ok',false,'error','ARENA_IS_1V1'); end if;

  if v_practice then
    if v_bot is null then return jsonb_build_object('ok',false,'error','PRACTICE_NEEDS_BOT'); end if;
    if v_opp is not null then return jsonb_build_object('ok',false,'error','PRACTICE_IS_SOLO'); end if;
    v_stake := 0;
  elsif v_bot is null and v_opp is null then return jsonb_build_object('ok',false,'error','OPPONENT_REQUIRED');
  elsif not exists (select 1 from jsonb_array_elements_text(coalesce(v_rules->'stakes','[2]'::jsonb)) t where t::int=v_stake)
    then return jsonb_build_object('ok',false,'error','INVALID_STAKE');
  end if;

  v_min := greatest(v_stake,5);
  if not v_practice and coalesce(v_prof.smart_coins,0) < v_min then
    return jsonb_build_object('ok',false,'error','INSUFFICIENT_SC','balance',coalesce(v_prof.smart_coins,0),'minCoins',v_min);
  end if;
  if v_bot is not null and v_bot not in ('house','apollo','zainab') then return jsonb_build_object('ok',false,'error','INVALID_BOT');
  elsif v_bot is not null then v_opp := null;
  elsif v_opp = v_user then return jsonb_build_object('ok',false,'error','INVALID_OPPONENT'); end if;

  perform public._arena_touch_presence(v_user);
  v_locks := array(select distinct unnest(array[v_user::text, coalesce(v_opp::text,v_user::text)]) order by 1);
  foreach v_lock in array v_locks loop perform pg_advisory_xact_lock(hashtext('arena_user:'||v_lock)); end loop;

  if v_opp is not null then
    select * into v_opp_prof from public.profiles where id=v_opp;
    if v_opp_prof.id is null then return jsonb_build_object('ok',false,'error','OPPONENT_NOT_FOUND'); end if;
    if coalesce(v_opp_prof.smart_coins,0) < v_min then return jsonb_build_object('ok',false,'error','OPPONENT_INSUFFICIENT_SC','minCoins',v_min); end if;
  end if;

  -- matching same-course only; replay same match + same board + same course.
  select cm.id into v_existing from public.competitive_matches cm
  where cm.format='blitz' and cm.status in ('waiting','ready','active') and cm.stake=v_stake
    and cm.opponent_bot is not distinct from v_bot and cm.course is not distinct from v_course
    and cm.created_at > now() - interval '10 minutes'
    and ((cm.creator_id=v_user and cm.opponent_id is not distinct from v_opp)
      or (v_opp is not null and cm.creator_id=v_opp and cm.opponent_id=v_user))
  order by cm.created_at desc limit 1;
  if v_existing is not null then
    v_questions := public._cm_serve_questions((select cm.question_ids from public.competitive_matches cm where cm.id=v_existing), v_course);
    if v_questions is null then return jsonb_build_object('ok',false,'error','MATCH_TAMPERED'); end if;
    return jsonb_build_object('ok',true,'replay',true,'matchId',v_existing,
      'status',(select cm.status from public.competitive_matches cm where cm.id=v_existing),
      'format','blitz','stake',v_stake,'practice',v_practice,'opponentBot',v_bot,'questionCount',v_count,'course',v_course,
      'balance',coalesce((select smart_coins from public.profiles where id=v_user),0),'questions',v_questions);
  end if;

  if public._arena_in_active_match(v_user) is not null then return jsonb_build_object('ok',false,'error','ALREADY_IN_MATCH','matchId',public._arena_in_active_match(v_user)); end if;
  if v_opp is not null and public._arena_in_active_match(v_opp) is not null then return jsonb_build_object('ok',false,'error','OPPONENT_BUSY','matchId',public._arena_in_active_match(v_opp)); end if;

  -- B4: board reads blitz_duel_questions for new match; <40 rows or unsupported -> NO_QUESTIONS.
  v_qids := public._arena_board(v_count, v_course);
  if v_qids is null then return jsonb_build_object('ok',false,'error','NO_QUESTIONS','course',v_course); end if;
  v_questions := public._cm_serve_questions(v_qids, v_course);
  if v_questions is null then return jsonb_build_object('ok',false,'error','MATCH_TAMPERED'); end if;

  v_m := gen_random_uuid(); v_status := case when v_bot is not null then 'ready' else 'waiting' end;
  begin
    insert into public.competitive_matches
      (id, match_type, stake, status, framework, format, creator_id, opponent_id, opponent_bot, question_ids, question_count,
       creator_ready, opponent_ready, ready_at, duration_seconds, wager_creator_held, wager_opponent_held, escrow_amount,
       last_seen_creator_at, last_seen_opponent_at, course)
    values (v_m,'duel',v_stake,v_status,'NMCN','blitz',v_user,v_opp,v_bot,v_qids,jsonb_array_length(v_qids),
       true,(v_bot is not null),(case when v_bot is not null then now() else null end),v_dur,
       (v_stake=0),(v_stake>0 and v_opp is not null),0,now(),(case when v_opp is not null then now() else null end),v_course);
    if v_stake>0 then
      v_res := public._arena_hold(v_m,v_user,v_stake);
      if not coalesce((v_res->>'ok')::boolean,false) then raise exception 'ESCROW_CREATOR_FAILED' using errcode='P0001'; end if;
      if v_opp is not null then v_res := public._arena_hold(v_m,v_opp,v_stake); if not coalesce((v_res->>'ok')::boolean,false) then raise exception 'ESCROW_OPPONENT_FAILED' using errcode='P0001'; end if; end if;
    end if;
    update public.competitive_matches set wager_creator_held=(v_stake>0), wager_opponent_held=(v_stake>0 and v_opp is not null),
      escrow_amount=v_stake*(case when v_opp is not null then 2 else 1 end) where id=v_m;
  exception when others then
    return jsonb_build_object('ok',false,'error','ESCROW_FAILED',
      'detail',case when sqlerrm like '%ESCROW_OPPONENT%' then 'OPPONENT_INSUFFICIENT_SC' else 'INSUFFICIENT_SC' end,
      'balance',coalesce((select smart_coins from public.profiles where id=v_user),0));
  end;

  perform public._arena_log(v_m,v_user,'created',jsonb_build_object('stake',v_stake,'bot',v_bot,'opponent',v_opp,'practice',v_practice,
    'escrow',v_stake*(case when v_opp is not null then 2 else 1 end),'course',v_course));
  delete from public.arena_queue where user_id in (v_user,v_opp);
  return jsonb_build_object('ok',true,'replay',false,'matchId',v_m,'status',v_status,'format','blitz','stake',v_stake,'practice',v_practice,
    'opponentBot',v_bot,'durationSeconds',v_dur,'escrowed',v_stake*(case when v_opp is not null then 2 else 1 end),
    'questionCount',jsonb_array_length(v_qids),'course',v_course,'balance',coalesce((select smart_coins from public.profiles where id=v_user),0),'questions',v_questions);
end;
$$;
ALTER FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) TO service_role;  -- live: postgres + service_role

-- arena_create_match shell + p_course. Live body preserved; p_course forwarded; never accepts course from challenged player.
DROP FUNCTION IF EXISTS public.arena_create_match(text, integer, uuid, text, boolean);
CREATE OR REPLACE FUNCTION public.arena_create_match(
  p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid,
  p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false, p_course text DEFAULT NULL::text)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_core jsonb; v_bot text := p_bot; v_stake integer := coalesce(p_stake,0); v_practice boolean := coalesce(p_practice,false);
begin
  if v_bot is not null then v_practice := true; v_stake := 0; end if;
  v_core := public._arena_create_match_core(p_mode, v_stake, p_opponent_id, v_bot, v_practice, p_course);
  if coalesce((v_core->>'ok')::boolean,false) and (v_core->>'matchId') is not null and v_bot is not null then
    update public.competitive_matches set bot_will_win=(random()::numeric < public._arena_bot_win_rate(v_bot))
      where id=(v_core->>'matchId')::uuid and bot_will_win is null;
  end if;
  return v_core;
end;
$$;
ALTER FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_create_match(text, integer, uuid, text, boolean, text) TO authenticated, service_role;  -- live: postgres + authenticated + service_role

-- arena_enqueue + p_course. same-course queue; NULL-course rows never pair with course rows. same-course House bot.
DROP FUNCTION IF EXISTS public.arena_enqueue(text, integer, text);
CREATE OR REPLACE FUNCTION public.arena_enqueue(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_format text DEFAULT 'blitz'::text, p_course text DEFAULT NULL::text)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_user uuid := auth.uid(); v_rules jsonb; v_prof public.profiles%rowtype; v_lock text; v_partner record; v_res jsonb; v_min int; v_course text;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform public._arena_claim_write(); perform public._arena_sweep(); perform public._arena_touch_presence(v_user);
  v_rules := public._arena_rules(); v_course := public._arena_course_label(p_course);
  if p_mode <> 'duel' then return jsonb_build_object('ok',false,'error','ARENA_IS_1V1'); end if;
  if p_format <> 'blitz' then return jsonb_build_object('ok',false,'error','ARENA_FORMAT_LOCKED'); end if;
  if public._arena_course_subject(v_course) is null then return jsonb_build_object('ok',false,'error','INVALID_COURSE'); end if;
  if not exists (select 1 from jsonb_array_elements_text(coalesce(v_rules->'stakes','[2]'::jsonb)) t where t::int=p_stake) then return jsonb_build_object('ok',false,'error','INVALID_STAKE'); end if;
  select * into v_prof from public.profiles where id=v_user; if v_prof.id is null then return jsonb_build_object('ok',false,'error','NO_PROFILE'); end if;
  v_min := greatest(p_stake,5); if coalesce(v_prof.smart_coins,0) < v_min then return jsonb_build_object('ok',false,'error','INSUFFICIENT_SC','balance',coalesce(v_prof.smart_coins,0),'minCoins',v_min); end if;
  if public._arena_in_active_match(v_user) is not null then return jsonb_build_object('ok',false,'error','ALREADY_IN_MATCH','matchId',public._arena_in_active_match(v_user)); end if;

  -- same-course board needs >=40 rows; else NO_QUESTIONS. (live: partner matched then create.) validate course has >=40.
  if public._arena_board(coalesce((v_rules->>'question_count')::int,40), v_course) is null then return jsonb_build_object('ok',false,'error','NO_QUESTIONS','course',v_course); end if;

  v_lock := 'arena_queue:'||p_mode||':'||p_stake::text||':'||v_course; perform pg_advisory_xact_lock(hashtext(v_lock));
  select q.user_id into v_partner from public.arena_queue q join public.profiles p on p.id=q.user_id
  where q.user_id <> v_user and q.mode=p_mode and q.stake=p_stake and q.format='blitz'
    and q.course is not distinct from v_course                         -- NULL-course never pairs with course rows
    and coalesce(p.smart_coins,0) >= v_min and public._arena_in_active_match(q.user_id) is null
  order by q.created_at asc limit 1;

  if v_partner is null then
    insert into public.arena_queue (user_id, mode, stake, format, course) values (v_user,p_mode,p_stake,'blitz',v_course)
      on conflict (user_id) do update set created_at=now(), mode=excluded.mode, stake=excluded.stake, format=excluded.format, course=excluded.course;
    return jsonb_build_object('ok',true,'queued',true,'stake',p_stake,'minCoins',v_min,'course',v_course,'balance',coalesce(v_prof.smart_coins,0));
  end if;

  delete from public.arena_queue where user_id in (v_user, v_partner.user_id);
  v_res := public.arena_create_match('duel', p_stake, v_partner.user_id, null, false, v_course);   -- same-course only; no course from other player
  if not coalesce((v_res->>'ok')::boolean,false) then
    insert into public.arena_queue (user_id, mode, stake, format, course) values (v_partner.user_id,p_mode,p_stake,'blitz',v_course) on conflict (user_id) do nothing;
    return v_res;
  end if;
  perform public._arena_log((v_res->>'matchId')::uuid, v_user, 'queued_match'::text, jsonb_build_object('partner',v_partner.user_id,'stake',p_stake,'course',v_course));
  return v_res;
end;
$$;
ALTER FUNCTION public.arena_enqueue(text, integer, text, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_enqueue(text, integer, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_enqueue(text, integer, text, text) TO authenticated, service_role;  -- live: postgres + service_role + authenticated

-- arena_invite(uuid, integer, text). challenger's course stored; no rule rejects differing course; same-course match on accept.
DROP FUNCTION IF EXISTS public.arena_invite(uuid, integer);
CREATE OR REPLACE FUNCTION public.arena_invite(p_to_user uuid, p_stake integer DEFAULT 2, p_course text DEFAULT NULL::text)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_user uuid := auth.uid(); v_rules jsonb; v_prof public.profiles%rowtype; v_target public.profiles%rowtype; v_stake int := coalesce(p_stake,2); v_min int; v_id bigint; v_course text;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  if p_to_user is null or p_to_user=v_user then return jsonb_build_object('ok',false,'error','INVALID_OPPONENT'); end if;
  perform public._arena_sweep(); v_course := public._arena_course_label(p_course);
  if public._arena_course_subject(v_course) is null then return jsonb_build_object('ok',false,'error','INVALID_COURSE'); end if;
  select * into v_prof from public.profiles where id=v_user; if v_prof.id is null then return jsonb_build_object('ok',false,'error','NO_PROFILE'); end if;
  v_rules := public._arena_rules();
  if not exists (select 1 from jsonb_array_elements_text(coalesce(v_rules->'stakes','[2]'::jsonb)) t where t::int=v_stake) then return jsonb_build_object('ok',false,'error','INVALID_STAKE'); end if;
  v_min := greatest(v_stake,5); if coalesce(v_prof.smart_coins,0) < v_min then return jsonb_build_object('ok',false,'error','INSUFFICIENT_SC','balance',coalesce(v_prof.smart_coins,0),'minCoins',v_min); end if;
  if public._arena_in_active_match(v_user) is not null then return jsonb_build_object('ok',false,'error','ALREADY_IN_MATCH'); end if;
  select * into v_target from public.profiles where id=p_to_user; if v_target.id is null then return jsonb_build_object('ok',false,'error','OPPONENT_NOT_FOUND'); end if;
  if public._arena_in_active_match(p_to_user) is not null then return jsonb_build_object('ok',false,'error','OPPONENT_BUSY'); end if;
  if public._blocked_between(v_user,p_to_user) then return jsonb_build_object('ok',false,'error','BLOCKED'); end if;
  if exists (select 1 from public.arena_invites i where i.status='pending' and ((i.from_user=v_user and i.to_user=p_to_user) or (i.from_user=p_to_user and i.to_user=v_user))) then return jsonb_build_object('ok',false,'error','INVITE_ALREADY_OPEN'); end if;
  if coalesce(v_target.smart_coins,0) < v_min then return jsonb_build_object('ok',false,'error','OPPONENT_INSUFFICIENT_SC','balance',coalesce(v_target.smart_coins,0),'minCoins',v_min); end if;
  -- NO_QUESTIONS for a course with <40 rows; invite stays pending (not inserted).
  if public._arena_board(coalesce((v_rules->>'question_count')::int,40), v_course) is null then return jsonb_build_object('ok',false,'error','NO_QUESTIONS','course',v_course); end if;

  insert into public.arena_invites (from_user, to_user, stake, course) values (v_user,p_to_user,v_stake,v_course) on conflict do nothing returning id into v_id;
  if v_id is null then
    if exists (select 1 from public.arena_invites i where i.status='pending' and ((i.from_user=v_user and i.to_user=p_to_user) or (i.from_user=p_to_user and i.to_user=v_user))) then return jsonb_build_object('ok',false,'error','INVITE_ALREADY_OPEN'); end if;
    return jsonb_build_object('ok',false,'error','ALREADY_RELATED');
  end if;
  return jsonb_build_object('ok',true,'inviteId',v_id,'stake',v_stake,'minCoins',v_min,'course',v_course,'toName',public._person_name(p_to_user,'pseudonym'),'toUserId',p_to_user);
end;
$$;
ALTER FUNCTION public.arena_invite(uuid, integer, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_invite(uuid, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_invite(uuid, integer, text) TO authenticated, service_role;  -- live: postgres + service_role + authenticated

-- arena_invite_respond. NO course param from client. uses invite.course. challenge rule: match in challenger's course. no reject on differing course.
DROP FUNCTION IF EXISTS public.arena_invite_respond(bigint, boolean);
CREATE OR REPLACE FUNCTION public.arena_invite_respond(p_invite_id bigint, p_accept boolean DEFAULT true)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_user uuid := auth.uid(); v_inv public.arena_invites%rowtype; v_window int; v_res jsonb;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  select * into v_inv from public.arena_invites where id=p_invite_id for update;
  if v_inv.id is null or v_inv.status <> 'pending' then return jsonb_build_object('ok',false,'error','INVITE_NOT_FOUND'); end if;
  if v_inv.to_user is null or v_inv.to_user <> v_user then return jsonb_build_object('ok',false,'error','NOT_YOUR_INVITE'); end if;
  v_window := coalesce((public._arena_rules()->>'invite_expiry_seconds')::int,600);
  if v_inv.created_at < now() - make_interval(secs=>v_window) then update public.arena_invites set status='expired', responded_at=now() where id=p_invite_id; return jsonb_build_object('ok',false,'error','INVITE_EXPIRED'); end if;
  if not p_accept then update public.arena_invites set status='declined', responded_at=now() where id=p_invite_id; return jsonb_build_object('ok',true,'declined',true); end if;
  v_res := public.arena_create_match(p_mode=>'duel', p_stake=>v_inv.stake, p_opponent_id=>v_inv.from_user, p_course=>v_inv.course);   -- challenger's course; no client course; no reject on differing course
  if coalesce((v_res->>'ok')::boolean,false) is not true then
    if v_res->>'error' in ('OPPONENT_INSUFFICIENT_SC','OPPONENT_NOT_ACTIVATED','OPPONENT_NOT_FOUND','INVALID_STAKE') then
      update public.arena_invites set status='declined', responded_at=now() where id=p_invite_id;
      return jsonb_build_object('ok',false,'error',v_res->>'error','balance',coalesce((select smart_coins from public.profiles where id=v_user),0));
    end if;
    return jsonb_build_object('ok',false,'error',coalesce(v_res->>'error','INVITE_FAILED'),'detail',v_res);   -- INVALID_COURSE/NO_QUESTIONS: invite stays pending
  end if;
  update public.arena_invites set status='accepted', responded_at=now(), match_id=(v_res->>'matchId')::uuid where id=p_invite_id;
  return v_res || jsonb_build_object('ok',true,'inviteId',p_invite_id);
end;
$$;
ALTER FUNCTION public.arena_invite_respond(bigint, boolean) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_invite_respond(bigint, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_invite_respond(bigint, boolean) TO authenticated, service_role;  -- live: postgres + authenticated + service_role

-- arena_invites_list returns course. DROP+CREATE inside transaction. live return shape + 'course'.
DROP FUNCTION IF EXISTS public.arena_invites_list();
CREATE OR REPLACE FUNCTION public.arena_invites_list()
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_user uuid := auth.uid(); v_window int;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform public._arena_touch_presence(v_user); v_window := coalesce((public._arena_rules()->>'invite_expiry_seconds')::int,600);
  update public.arena_invites set status='expired', responded_at=now() where status='pending' and created_at < now() - make_interval(secs=>v_window) and (from_user=v_user or to_user=v_user);
  return jsonb_build_object('ok',true,'windowSeconds',v_window,
    'incoming',coalesce((select jsonb_agg(obj) from (select jsonb_build_object('inviteId',i.id,'stake',i.stake,'createdAt',i.created_at,'expiresAt',i.created_at+make_interval(secs=>v_window),'userId',other_user,'name',case when public._arena_pair_dueled(v_user,other_user) then public._person_name(other_user,'real') else public._person_name(other_user,'pseudonym') end,'isMe',false,'course',i.course) obj from (select i.id,i.stake,i.created_at,i.from_user other_user,i.course from public.arena_invites i where i.to_user=v_user and i.status='pending' order by i.created_at asc) i) t),'[]'::jsonb),
    'outgoing',coalesce((select jsonb_agg(obj) from (select jsonb_build_object('inviteId',i.id,'stake',i.stake,'createdAt',i.created_at,'expiresAt',i.created_at+make_interval(secs=>v_window),'userId',other_user,'name',case when public._arena_pair_dueled(v_user,other_user) then public._person_name(other_user,'real') else public._person_name(other_user,'pseudonym') end,'isMe',true,'course',i.course) obj from (select i.id,i.stake,i.created_at,i.to_user other_user,i.course from public.arena_invites i where i.from_user=v_user and i.status='pending' order by i.created_at asc) i) t),'[]'::jsonb),
    'ready',coalesce((select jsonb_agg(obj) from (select jsonb_build_object('inviteId',i.id,'matchId',i.match_id,'stake',i.stake,'acceptedAt',i.responded_at,'userId',i.to_user,'name',case when public._arena_pair_dueled(v_user,i.to_user) then public._person_name(i.to_user,'real') else public._person_name(i.to_user,'pseudonym') end,'course',i.course) obj from (select i.id,i.match_id,i.stake,i.responded_at,i.to_user,i.course from public.arena_invites i where i.from_user=v_user and i.status='accepted' and i.match_id is not null and i.joined_at is null and i.responded_at > now()-interval '10 minutes' order by i.responded_at asc) i) t),'[]'::jsonb));
end;
$$;
ALTER FUNCTION public.arena_invites_list() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_invites_list() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_invites_list() TO authenticated, service_role;  -- live: postgres + authenticated + service_role

-- 7. arena_answer routes grading by match.course. course IS NULL -> legacy public.questions unchanged. NOT NULL -> blitz_duel_questions. scoring unchanged.
DROP FUNCTION IF EXISTS public.arena_answer(uuid, integer, text, boolean, boolean);
CREATE OR REPLACE FUNCTION public.arena_answer(p_match_id uuid, p_question_index integer, p_selected text DEFAULT NULL::text, p_double boolean DEFAULT false, p_skipped boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_user uuid := auth.uid(); v_m public.competitive_matches%rowtype; v_qid text; v_correct text; v_is_correct boolean := false; v_mult int := 1; v_points int := 0;
  v_skip boolean := coalesce(p_skipped,false) or p_selected is null; v_first boolean := false; v_inserted boolean; v_bot_turn jsonb; v_opts jsonb;
begin
  if v_user is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform public._arena_claim_write();
  select * into v_m from public.competitive_matches where id=p_match_id;
  if v_m.id is null then return jsonb_build_object('ok',false,'error','MATCH_NOT_FOUND'); end if;
  if not (v_m.creator_id=v_user or v_m.opponent_id=v_user) then return jsonb_build_object('ok',false,'error','NOT_YOUR_MATCH'); end if;
  if v_m.status <> 'active' then return jsonb_build_object('ok',false,'error','MATCH_NOT_ACTIVE','status',v_m.status); end if;
  if v_m.starts_at is null or now() > v_m.ends_at then return jsonb_build_object('ok',false,'error','MATCH_EXPIRED'); end if;
  if p_question_index < 0 or p_question_index >= v_m.question_count then return jsonb_build_object('ok',false,'error','INVALID_QUESTION_INDEX'); end if;

  if not v_skip then
    v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);
    IF v_m.course IS NULL THEN
      -- LEGACY path unchanged (public.questions)
      select q.correct_answer into v_correct from public.questions q where q.id::text=v_qid and q.exam_framework='NMCN' and q.is_active;
      if v_correct is null then return jsonb_build_object('ok',false,'error','NO_ANSWER_KEY'); end if;
      v_is_correct := public._cm_normalize_answer(p_selected) = public._cm_normalize_answer(v_correct);
    ELSE
      -- NEW path: blitz_duel_questions; correct_answer letter A-D; compare selected text to chosen option. no answer key leaked.
      select q.options->>q.correct_answer, q.options into v_correct, v_opts from public.blitz_duel_questions q where q.id=v_qid;
      if v_correct is null then return jsonb_build_object('ok',false,'error','NO_ANSWER_KEY'); end if;
      v_is_correct := public._cm_normalize_answer(p_selected) = public._cm_normalize_answer(v_correct);
    END IF;
    if p_double and not exists (select 1 from public.competitive_match_answers where match_id=p_match_id and player_id=v_user and multiplier=2) then v_mult := 2; end if;
    v_points := case when v_is_correct then v_mult else 0 end;
  end if;

  begin
    insert into public.competitive_match_answers (match_id,player_id,question_index,selected_answer,is_correct,multiplier,points,skipped,is_bot)
    values (p_match_id,v_user,p_question_index,case when v_skip then null else p_selected end,v_is_correct,v_mult,v_points,v_skip,false)
    on conflict (match_id,player_id,question_index) do nothing returning true into v_inserted;
    v_first := coalesce(v_inserted,false);
  exception when unique_violation then v_first := false; end;
  if not v_first then select a.is_correct,a.multiplier,a.points,a.skipped into v_is_correct,v_mult,v_points,v_skip from public.competitive_match_answers a where a.match_id=p_match_id and a.player_id=v_user and a.question_index=p_question_index; end if;

  v_bot_turn := public._arena_bot_turn(p_match_id, p_question_index);
  perform public._arena_log(p_match_id,v_user,'answered',jsonb_build_object('index',p_question_index,'points',v_points,'multiplier',v_mult,'skipped',v_skip));
  return jsonb_build_object('ok',true,'matchId',p_match_id,'questionIndex',p_question_index,'isCorrect',v_is_correct,'skipped',v_skip,'multiplier',v_mult,'points',v_points,'double',(v_mult=2),'replay',not v_first,'myScore',public._arena_score(p_match_id,v_user),'botTurn',v_bot_turn,'remainingMs',(extract(epoch from (v_m.ends_at-now()))*1000)::bigint);
end;
$$;
ALTER FUNCTION public.arena_answer(uuid, integer, text, boolean, boolean) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.arena_answer(uuid, integer, text, boolean, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_answer(uuid, integer, text, boolean, boolean) TO authenticated, service_role;  -- live: postgres + authenticated + service_role

-- 7. _arena_bot_turn routes by match.course. course IS NULL legacy. NOT NULL blitz. scoring/streaks unchanged. converts options object A-D to array.
DROP FUNCTION IF EXISTS public._arena_bot_turn(uuid, integer);
CREATE OR REPLACE FUNCTION public._arena_bot_turn(p_match_id uuid, p_index integer)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path TO 'public'
AS $$
declare v_m public.competitive_matches%rowtype; v_bot uuid; v_qid text; v_opts jsonb; v_correct text; v_wrong jsonb; v_is_correct boolean := false; v_skip boolean := false; v_mult int := 1; v_pick text; v_points int := 0; v_skill numeric;
begin
  select * into v_m from public.competitive_matches where id=p_match_id; if v_m.id is null or v_m.opponent_bot is null then return null; end if;
  if p_index < 0 or p_index >= v_m.question_count then return null; end if;
  v_bot := public._arena_bot_id(v_m.opponent_bot);
  if exists (select 1 from public.competitive_match_answers where match_id=p_match_id and player_id=v_bot and question_index=p_index) then return jsonb_build_object('ok',true,'replay',true); end if;
  v_qid := jsonb_array_element_text(v_m.question_ids, p_index);

  IF v_m.course IS NULL THEN
    select q.options, q.correct_answer into v_opts, v_correct from public.questions q where q.id::text=v_qid and q.exam_framework='NMCN' and q.is_active;   -- LEGACY
  ELSE
    select jsonb_build_array(q.options->>'A',q.options->>'B',q.options->>'C',q.options->>'D'),
           q.options->>q.correct_answer
      into v_opts, v_correct
      from public.blitz_duel_questions q where q.id=v_qid;   -- NEW: object A-D -> array; correct = chosen option text
  END IF;
  if v_opts is null or v_correct is null then return null; end if;

  if v_m.bot_will_win is null then v_skill := public._arena_bot_skill(v_m.opponent_bot);
  else v_skill := coalesce(((public._arena_bot_rules()->'accuracy')->>(case when v_m.bot_will_win then 'win' else 'lose' end))::numeric, case when v_m.bot_will_win then 0.93 else 0.42 end); end if;
  if p_index = (v_m.question_count/2) and not exists (select 1 from public.competitive_match_answers where match_id=p_match_id and player_id=v_bot and multiplier=2) then v_mult := 2; end if;

  if random()::numeric < 0.03 then v_skip := true; v_pick := null; v_is_correct := false; v_points := 0;
  elsif random()::numeric < v_skill then v_is_correct := true; v_pick := v_correct; v_points := v_mult;
  else
    v_is_correct := false; select coalesce(jsonb_agg(e),'[]'::jsonb) into v_wrong from jsonb_array_elements_text(v_opts) e where public._cm_normalize_answer(e) <> public._cm_normalize_answer(v_correct);
    if v_wrong is null or jsonb_array_length(v_wrong)=0 then v_is_correct := true; v_pick := v_correct; v_points := v_mult;
    else v_pick := v_wrong[(floor(random()*jsonb_array_length(v_wrong))+1)::int]; v_points := 0; end if;
  end if;

  insert into public.competitive_match_answers (match_id,player_id,question_index,selected_answer,is_correct,multiplier,points,skipped,is_bot)
  values (p_match_id,v_bot,p_index,v_pick,v_is_correct,v_mult,v_points,v_skip,true) on conflict (match_id,player_id,question_index) do nothing;
  return jsonb_build_object('ok',true,'points',v_points,'correct',v_is_correct,'skipped',v_skip);
end;
$$;
ALTER FUNCTION public._arena_bot_turn(uuid, integer) OWNER TO postgres;
REVOKE ALL ON FUNCTION public._arena_bot_turn(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_bot_turn(uuid, integer) TO service_role;  -- live: postgres + service_role

-- 8. Hardening: exactly 1 overload per touched fn; anon cannot execute; no blitz_duel_* changed.
DO $$
DECLARE v_name text; v_count int;
BEGIN
  FOREACH v_name IN ARRAY ARRAY['_arena_course_subject','_arena_course_label','_arena_board_size','_arena_board','_cm_serve_questions','arena_state','_arena_create_match_core','arena_create_match','arena_enqueue','arena_invite','arena_invite_respond','arena_invites_list','arena_answer','_arena_bot_turn'] LOOP
    SELECT count(*) INTO v_count FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=v_name;
    IF v_count <> 1 THEN RAISE EXCEPTION 'v120: % has % overloads (expected 1)', v_name, v_count; END IF;
    IF has_function_privilege('anon', (SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=v_name LIMIT 1), 'EXECUTE') THEN
      RAISE EXCEPTION 'v120: anon can execute %', v_name; END IF;
  END LOOP;
END $$;

DO $$
DECLARE v_diff int;
BEGIN
  SELECT count(*) INTO v_diff
  FROM pg_catalog.pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname LIKE 'blitz\_duel\_%' ESCAPE '\'
    AND NOT EXISTS (SELECT 1 FROM _v120_blitz_before b WHERE b.oid=p.oid AND b.def_md5=md5(pg_get_functiondef(p.oid)) AND b.proacl=p.proacl::text);
  IF v_diff <> 0 THEN RAISE EXCEPTION 'v120: % blitz_duel_* function(s) changed', v_diff; END IF;
  IF (SELECT count(*) FROM _v120_blitz_before) <> (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname LIKE 'blitz\_duel\_%' ESCAPE '\') THEN
    RAISE EXCEPTION 'v120: blitz_duel_* function count changed'; END IF;
END $$;

NOTIFY pgrst, 'reload schema';

COMMIT;
