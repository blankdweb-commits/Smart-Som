-- migration-v121-arena-results-and-pool.sql
-- Enhances 1v1 Arena (Rumble) on top of v120:
--   1. arena_courses() — live eligible course list & counts from public.blitz_duel_questions (no drift).
--   2. _arena_course_subject() — maps picker keys AND exact blitz_duel_questions.subject values.
--   3. _arena_board() — enforces exact p_count eligibility from blitz_duel_questions (never falls back to public.questions).
--   4. _arena_serve_questions() — strictly partitioned serving by match.course (no fallback to public.questions for 1v1).
--   5. _arena_review() — reads public.blitz_duel_questions for v_m.course IS NOT NULL, preserves fail-closed terminal gate, adds course/topic/difficulty/answeredAt.
--   6. _arena_match_courses() & _arena_settlement_summary() — real courses played, per-course stats, and ledger-verified SC settlement state.
--   7. arena_state(), _arena_resolve(), arena_outcome() — expose authoritative timestamps, duration, coursesPlayed, courseBreakdown, settlement, userIds, answeredAt.
--   8. arena_history() — authoritative match history with matchId for deep-linking to results.
--
-- Prerequisite: migration-v120-arena-1v1-bank-functions.sql (and v119 if Reproductive Health is desired).
-- One transaction. No DML on existing rows. Does not touch blitz_duel_* functions.

BEGIN;

-- Snapshot blitz_duel_* BEFORE any change; verified identical at end.
CREATE TEMP TABLE _v121_blitz_before ON COMMIT DROP AS
  SELECT p.oid, p.proname, md5(pg_get_functiondef(p.oid)) AS def_md5, p.proacl::text AS proacl
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname LIKE 'blitz\_duel\_%' ESCAPE '\';

-- 1. Course mapping helper: supports canonical short keys AND exact subjects present in blitz_duel_questions.
CREATE OR REPLACE FUNCTION public._arena_course_subject(p_course text)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT CASE nullif(btrim(p_course), '')
    WHEN 'Pharmacology' THEN 'Pharmacology'
    WHEN 'FON' THEN 'Foundation of Nursing'
    WHEN 'Medsurg' THEN 'Medical-Surgical Nursing'
    WHEN 'Anatomy' THEN 'Anatomy & Physiology'
    WHEN 'Reproductive Health' THEN 'Reproductive Health and Maternity Nursing'
    ELSE (
      SELECT q.subject
      FROM public.blitz_duel_questions q
      WHERE q.subject = nullif(btrim(p_course), '')
      LIMIT 1
    )
  END;
$$;
REVOKE ALL ON FUNCTION public._arena_course_subject(text) FROM PUBLIC, anon, authenticated, service_role;

-- 2. Live eligible course catalog read directly from public.blitz_duel_questions.
CREATE OR REPLACE FUNCTION public.arena_courses()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_min_required integer;
  v_courses jsonb;
BEGIN
  IF v_user IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  END IF;

  v_min_required := coalesce((public._arena_rules() ->> 'question_count')::integer, 40);

  SELECT coalesce(jsonb_agg(row_obj ORDER BY eligible DESC, sort_order ASC, subject ASC), '[]'::jsonb)
    INTO v_courses
  FROM (
    SELECT
      subject,
      CASE subject
        WHEN 'Foundation of Nursing' THEN 'FON'
        WHEN 'Medical-Surgical Nursing' THEN 'Medsurg'
        WHEN 'Anatomy & Physiology' THEN 'Anatomy'
        WHEN 'Reproductive Health and Maternity Nursing' THEN 'Reproductive Health'
        WHEN 'Pharmacology' THEN 'Pharmacology'
        ELSE subject
      END AS course_key,
      CASE subject
        WHEN 'Foundation of Nursing' THEN 1
        WHEN 'Medical-Surgical Nursing' THEN 2
        WHEN 'Anatomy & Physiology' THEN 3
        WHEN 'Reproductive Health and Maternity Nursing' THEN 4
        WHEN 'Pharmacology' THEN 5
        ELSE 10
      END AS sort_order,
      n >= v_min_required AS eligible,
      jsonb_build_object(
        'courseKey', CASE subject
          WHEN 'Foundation of Nursing' THEN 'FON'
          WHEN 'Medical-Surgical Nursing' THEN 'Medsurg'
          WHEN 'Anatomy & Physiology' THEN 'Anatomy'
          WHEN 'Reproductive Health and Maternity Nursing' THEN 'Reproductive Health'
          WHEN 'Pharmacology' THEN 'Pharmacology'
          ELSE subject
        END,
        'subject', subject,
        'label', subject,
        'questionCount', n,
        'minRequired', v_min_required,
        'eligible', (n >= v_min_required)
      ) AS row_obj
    FROM (
      SELECT
        q.subject,
        count(DISTINCT lower(trim(q.question_text)))::integer AS n
      FROM public.blitz_duel_questions q
      WHERE q.subject IS NOT NULL
        AND trim(q.subject) <> ''
        AND q.question_text IS NOT NULL
        AND trim(q.question_text) <> ''
        AND q.correct_answer IS NOT NULL
        AND q.correct_answer IN ('A', 'B', 'C', 'D')
        AND q.options IS NOT NULL
        AND jsonb_typeof(q.options) = 'object'
        AND length(coalesce(q.options ->> 'A', '')) > 0
        AND length(coalesce(q.options ->> 'B', '')) > 0
        AND length(coalesce(q.options ->> 'C', '')) > 0
        AND length(coalesce(q.options ->> 'D', '')) > 0
      GROUP BY q.subject
    ) counts
  ) shaped;

  RETURN jsonb_build_object(
    'ok', true,
    'minRequired', v_min_required,
    'courses', v_courses
  );
END;
$$;
REVOKE ALL ON FUNCTION public.arena_courses() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_courses() TO authenticated, service_role;

-- 3. Board selection: strictly reads public.blitz_duel_questions; returns NULL if < p_count valid rows.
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
  v_need integer := greatest(coalesce(p_count, 40), 4);
BEGIN
  v_subject := public._arena_course_subject(p_course);
  IF v_subject IS NULL THEN
    RETURN NULL;
  END IF;

  v_ids := array(
    SELECT z.id FROM (
      SELECT c.id, c.diff_rank,
             (floor(random() * 1000000000))::int AS sub_key,
             (floor(random() * 1000000000))::int AS within_subject,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.id) AS rn_by_diff
      FROM (
        SELECT DISTINCT ON (lower(trim(q.question_text)))
          q.id,
          CASE lower(coalesce(q.difficulty, ''))
            WHEN 'easy' THEN 0
            WHEN 'moderate' THEN 1
            WHEN 'medium' THEN 1
            WHEN 'hard' THEN 2
            WHEN 'expert' THEN 3
            ELSE 0
          END AS diff_rank,
          q.question_text
        FROM public.blitz_duel_questions q
        WHERE q.subject = v_subject
          AND q.question_text IS NOT NULL AND trim(q.question_text) <> ''
          AND q.correct_answer IS NOT NULL AND q.correct_answer IN ('A', 'B', 'C', 'D')
          AND q.options IS NOT NULL AND jsonb_typeof(q.options) = 'object'
          AND length(coalesce(q.options ->> 'A', '')) > 0
          AND length(coalesce(q.options ->> 'B', '')) > 0
          AND length(coalesce(q.options ->> 'C', '')) > 0
          AND length(coalesce(q.options ->> 'D', '')) > 0
        ORDER BY lower(trim(q.question_text)), q.id
      ) c
    ) z
    LEFT JOIN (
      SELECT t.fill_rank, t.want
      FROM (VALUES (0, 8), (1, 12), (2, 12), (3, 8)) AS t(fill_rank, want)
    ) t ON t.fill_rank = z.diff_rank
    ORDER BY (CASE WHEN z.rn_by_diff <= coalesce(t.want, 0) THEN 0 ELSE 1 END), z.sub_key, z.within_subject
    LIMIT v_need
  );

  IF v_ids IS NULL OR coalesce(array_length(v_ids, 1), 0) < v_need THEN
    RETURN NULL;
  END IF;

  RETURN (
    SELECT coalesce(jsonb_agg(x.id::text ORDER BY x.ord), '[]'::jsonb)
    FROM unnest(v_ids) WITH ORDINALITY AS x(id, ord)
  );
END;
$$;
REVOKE ALL ON FUNCTION public._arena_board(integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_board(integer, text) TO service_role;

-- 4. Strictly partitioned Arena question server (no silent cross-pool fallback; zero answer key leak).
CREATE OR REPLACE FUNCTION public._arena_serve_questions(p_ids jsonb, p_course text DEFAULT NULL)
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
  v_i integer := 0;
BEGIN
  v_ids := (SELECT array_agg(v) FROM jsonb_array_elements_text(p_ids) v);
  IF v_ids IS NULL OR array_length(v_ids, 1) = 0 THEN
    RETURN NULL;
  END IF;

  IF p_course IS NOT NULL THEN
    -- 1v1 pool ONLY: public.blitz_duel_questions. Never reads public.questions.
    FOR v_row IN
      SELECT id, difficulty, question_type, question_text, options, subject, topic, ord
      FROM (
        SELECT q.id::text AS id,
               q.difficulty,
               NULL::text AS question_type,
               q.question_text,
               jsonb_build_array(q.options ->> 'A', q.options ->> 'B', q.options ->> 'C', q.options ->> 'D') AS options,
               q.subject,
               q.topic,
               array_position(v_ids, q.id::text) AS ord
        FROM public.blitz_duel_questions q
        WHERE q.id::text = ANY(v_ids)
          AND q.question_text IS NOT NULL
          AND q.correct_answer IS NOT NULL
          AND q.correct_answer IN ('A', 'B', 'C', 'D')
          AND q.options IS NOT NULL
          AND jsonb_typeof(q.options) = 'object'
          AND length(coalesce(q.options ->> 'A', '')) > 0
          AND length(coalesce(q.options ->> 'B', '')) > 0
          AND length(coalesce(q.options ->> 'C', '')) > 0
          AND length(coalesce(q.options ->> 'D', '')) > 0
      ) s
      ORDER BY ord
    LOOP
      v_out := v_out || jsonb_build_object(
        'index', v_i,
        'id', v_row.id,
        'difficulty', v_row.difficulty,
        'questionType', v_row.question_type,
        'question', v_row.question_text,
        'options', v_row.options,
        'subject', v_row.subject,
        'topic', v_row.topic
      );
      v_i := v_i + 1;
    END LOOP;
  ELSE
    -- Legacy pre-v120 NMCN matches ONLY.
    FOR v_row IN
      SELECT id, difficulty, question_type, question_text, options, subject, topic, ord
      FROM (
        SELECT q.id::text AS id,
               q.difficulty,
               q.question_type,
               q.question_text,
               q.options,
               q.subject_id AS subject,
               q.course_id AS topic,
               array_position(v_ids, q.id::text) AS ord
        FROM public.questions q
        WHERE q.id::text = ANY(v_ids)
          AND q.exam_framework = 'NMCN'
          AND q.is_active
          AND q.question_text IS NOT NULL
          AND q.correct_answer IS NOT NULL
          AND q.options IS NOT NULL
          AND jsonb_typeof(q.options) = 'array'
          AND jsonb_array_length(q.options) >= 2
      ) s
      ORDER BY ord
    LOOP
      v_out := v_out || jsonb_build_object(
        'index', v_i,
        'id', v_row.id,
        'difficulty', v_row.difficulty,
        'questionType', v_row.question_type,
        'question', v_row.question_text,
        'options', v_row.options,
        'subject', v_row.subject,
        'topic', v_row.topic
      );
      v_i := v_i + 1;
    END LOOP;
  END IF;

  IF v_i <> array_length(v_ids, 1) THEN
    RETURN NULL;
  END IF;
  RETURN v_out;
END;
$$;
REVOKE ALL ON FUNCTION public._arena_serve_questions(jsonb, text) FROM PUBLIC, anon, authenticated, service_role;

-- 5. Actual courses played & per-course performance breakdown from persisted question_ids + answers.
CREATE OR REPLACE FUNCTION public._arena_match_courses(
  p_question_ids jsonb,
  p_course text,
  p_match_id uuid,
  p_user uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_courses_played jsonb := '[]'::jsonb;
  v_breakdown jsonb := '[]'::jsonb;
BEGIN
  IF p_question_ids IS NULL OR jsonb_typeof(p_question_ids) <> 'array' THEN
    RETURN jsonb_build_object('coursesPlayed', '[]'::jsonb, 'courseBreakdown', '[]'::jsonb);
  END IF;

  IF p_course IS NOT NULL THEN
    WITH q_list AS (
      SELECT (e.ord - 1)::integer AS q_idx,
             coalesce(nullif(btrim(q.subject), ''), public._arena_course_subject(p_course), p_course) AS course_name
      FROM jsonb_array_elements_text(p_question_ids) WITH ORDINALITY AS e(qid, ord)
      LEFT JOIN public.blitz_duel_questions q ON q.id::text = e.qid
    ),
    agg AS (
      SELECT
        ql.course_name,
        count(*)::integer AS total_questions,
        count(a.question_index)::integer AS answered,
        count(*) FILTER (WHERE a.is_correct)::integer AS correct,
        count(*) FILTER (WHERE a.question_index IS NOT NULL AND NOT a.is_correct AND NOT a.skipped)::integer AS incorrect,
        count(*) FILTER (WHERE a.skipped)::integer AS skipped
      FROM q_list ql
      LEFT JOIN public.competitive_match_answers a
        ON a.match_id = p_match_id
       AND a.player_id = p_user
       AND a.question_index = ql.q_idx
      GROUP BY ql.course_name
    )
    SELECT
      coalesce(jsonb_agg(course_name ORDER BY total_questions DESC, course_name ASC), '[]'::jsonb),
      coalesce(jsonb_agg(jsonb_build_object(
        'course', course_name,
        'totalQuestions', total_questions,
        'answered', answered,
        'correct', correct,
        'incorrect', incorrect,
        'skipped', skipped,
        'accuracy', CASE WHEN answered > 0 THEN round((correct::numeric / answered) * 100)::integer ELSE NULL END
      ) ORDER BY total_questions DESC, course_name ASC), '[]'::jsonb)
    INTO v_courses_played, v_breakdown
    FROM agg;
  ELSE
    WITH q_list AS (
      SELECT (e.ord - 1)::integer AS q_idx,
             coalesce(nullif(btrim(q.subject_id), ''), 'NMCN General') AS course_name
      FROM jsonb_array_elements_text(p_question_ids) WITH ORDINALITY AS e(qid, ord)
      LEFT JOIN public.questions q ON q.id::text = e.qid
    ),
    agg AS (
      SELECT
        ql.course_name,
        count(*)::integer AS total_questions,
        count(a.question_index)::integer AS answered,
        count(*) FILTER (WHERE a.is_correct)::integer AS correct,
        count(*) FILTER (WHERE a.question_index IS NOT NULL AND NOT a.is_correct AND NOT a.skipped)::integer AS incorrect,
        count(*) FILTER (WHERE a.skipped)::integer AS skipped
      FROM q_list ql
      LEFT JOIN public.competitive_match_answers a
        ON a.match_id = p_match_id
       AND a.player_id = p_user
       AND a.question_index = ql.q_idx
      GROUP BY ql.course_name
    )
    SELECT
      coalesce(jsonb_agg(course_name ORDER BY total_questions DESC, course_name ASC), '[]'::jsonb),
      coalesce(jsonb_agg(jsonb_build_object(
        'course', course_name,
        'totalQuestions', total_questions,
        'answered', answered,
        'correct', correct,
        'incorrect', incorrect,
        'skipped', skipped,
        'accuracy', CASE WHEN answered > 0 THEN round((correct::numeric / answered) * 100)::integer ELSE NULL END
      ) ORDER BY total_questions DESC, course_name ASC), '[]'::jsonb)
    INTO v_courses_played, v_breakdown
    FROM agg;
  END IF;

  RETURN jsonb_build_object('coursesPlayed', v_courses_played, 'courseBreakdown', v_breakdown);
END;
$$;
REVOKE ALL ON FUNCTION public._arena_match_courses(jsonb, text, uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- 6. Authoritative SC Coin settlement summary read from persisted smart_coin_ledger + match state.
CREATE OR REPLACE FUNCTION public._arena_settlement_summary(
  p_match public.competitive_matches,
  p_user uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_stake integer := coalesce(p_match.stake, 0);
  v_entries jsonb := '[]'::jsonb;
  v_held integer := 0;
  v_received integer := 0;
  v_net integer := 0;
  v_has_hold boolean := false;
  v_has_release boolean := false;
  v_outcome text;
  v_status text := 'none';
BEGIN
  IF v_stake <= 0 THEN
    RETURN jsonb_build_object(
      'hasStake', false,
      'stakeCommitted', 0,
      'amountHeld', 0,
      'amountReceived', 0,
      'netChange', 0,
      'status', 'none',
      'wagerReleased', coalesce(p_match.wager_released, false),
      'ledgerEntries', '[]'::jsonb
    );
  END IF;

  SELECT
    coalesce(jsonb_agg(jsonb_build_object(
      'id', l.id,
      'amount', l.amount,
      'balanceAfter', l.balance_after,
      'reason', l.reason,
      'transactionType', l.transaction_type,
      'status', l.status,
      'createdAt', l.created_at
    ) ORDER BY l.created_at ASC, l.id ASC), '[]'::jsonb),
    coalesce(sum(abs(l.amount)) FILTER (WHERE l.amount < 0 AND l.status = 'verified'), 0)::integer,
    coalesce(sum(l.amount) FILTER (WHERE l.amount > 0 AND l.status = 'verified'), 0)::integer,
    coalesce(sum(l.amount) FILTER (WHERE l.status = 'verified'), 0)::integer,
    bool_or(l.amount < 0 AND l.status = 'verified'),
    bool_or(l.amount > 0 AND l.status = 'verified')
  INTO v_entries, v_held, v_received, v_net, v_has_hold, v_has_release
  FROM public.smart_coin_ledger l
  WHERE l.user_id = p_user
    AND l.ref_type = 'competitive_match'
    AND l.ref_id = p_match.id::text;

  v_outcome := p_match.outcome -> 'outcomes' ->> p_user::text;

  IF p_match.status IN ('completed', 'abandoned') AND coalesce(p_match.wager_released, false) THEN
    IF v_outcome = 'loss' THEN
      v_status := CASE WHEN coalesce(v_has_hold, false) THEN 'completed' ELSE 'pending' END;
    ELSIF v_outcome IN ('win', 'draw') OR p_match.status = 'abandoned' THEN
      v_status := CASE WHEN coalesce(v_has_release, false) THEN 'completed' ELSE 'pending' END;
    ELSE
      v_status := CASE WHEN coalesce(v_has_hold, false) THEN 'completed' ELSE 'pending' END;
    END IF;
  ELSE
    v_status := 'pending';
  END IF;

  RETURN jsonb_build_object(
    'hasStake', true,
    'stakeCommitted', v_stake,
    'amountHeld', v_held,
    'amountReceived', v_received,
    'netChange', CASE WHEN v_status = 'completed' THEN v_net ELSE NULL END,
    'status', v_status,
    'wagerReleased', coalesce(p_match.wager_released, false),
    'ledgerEntries', v_entries
  );
END;
$$;
REVOKE ALL ON FUNCTION public._arena_settlement_summary(public.competitive_matches, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- 7. Fail-closed post-match review supporting blitz_duel_questions + legacy public.questions.
CREATE OR REPLACE FUNCTION public._arena_review(p_match_id uuid, p_user uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_m public.competitive_matches%rowtype;
  v_out jsonb := '[]'::jsonb;
  v_row record;
  v_expl text;
BEGIN
  SELECT * INTO v_m FROM public.competitive_matches WHERE id = p_match_id;
  -- Fail closed: never expose answer keys or explanations before match ends.
  IF v_m.id IS NULL OR v_m.status NOT IN ('completed', 'abandoned') THEN
    RETURN NULL;
  END IF;
  IF NOT (v_m.creator_id = p_user OR v_m.opponent_id = p_user) THEN
    RETURN NULL;
  END IF;

  IF v_m.course IS NOT NULL THEN
    FOR v_row IN
      SELECT q.id::text AS id,
             q.question_text,
             jsonb_build_array(q.options ->> 'A', q.options ->> 'B', q.options ->> 'C', q.options ->> 'D') AS options,
             (q.options ->> q.correct_answer) AS correct_answer,
             q.explanation,
             q.difficulty,
             q.subject,
             q.topic,
             a.question_index,
             a.selected_answer,
             a.is_correct,
             a.multiplier,
             a.points,
             a.skipped,
             a.answered_at
      FROM public.competitive_match_answers a
      JOIN public.blitz_duel_questions q
        ON q.id::text = jsonb_array_element_text(v_m.question_ids, a.question_index)
      WHERE a.match_id = p_match_id AND a.player_id = p_user
      ORDER BY a.question_index
    LOOP
      v_expl := CASE
        WHEN v_row.explanation IS NULL THEN NULL
        WHEN jsonb_typeof(v_row.explanation) = 'array' THEN nullif(btrim(v_row.explanation ->> 0), '')
        WHEN jsonb_typeof(v_row.explanation) = 'string' THEN nullif(btrim(v_row.explanation #>> '{}'), '')
        ELSE v_row.explanation::text
      END;

      v_out := v_out || jsonb_build_object(
        'index', v_row.question_index,
        'questionId', v_row.id,
        'question', v_row.question_text,
        'options', v_row.options,
        'difficulty', v_row.difficulty,
        'course', v_row.subject,
        'subject', v_row.subject,
        'topic', v_row.topic,
        'selected', v_row.selected_answer,
        'isCorrect', v_row.is_correct,
        'skipped', v_row.skipped,
        'multiplier', v_row.multiplier,
        'points', v_row.points,
        'correctAnswer', v_row.correct_answer,
        'explanation', v_expl,
        'hint', NULL,
        'answeredAt', v_row.answered_at
      );
    END LOOP;
  ELSE
    FOR v_row IN
      SELECT q.id::text AS id,
             q.question_text,
             q.options,
             q.correct_answer,
             q.explanation,
             q.hint,
             q.difficulty,
             q.subject_id AS subject,
             q.course_id AS topic,
             a.question_index,
             a.selected_answer,
             a.is_correct,
             a.multiplier,
             a.points,
             a.skipped,
             a.answered_at
      FROM public.competitive_match_answers a
      JOIN public.questions q
        ON q.id::text = jsonb_array_element_text(v_m.question_ids, a.question_index)
      WHERE a.match_id = p_match_id AND a.player_id = p_user
      ORDER BY a.question_index
    LOOP
      v_out := v_out || jsonb_build_object(
        'index', v_row.question_index,
        'questionId', v_row.id,
        'question', v_row.question_text,
        'options', v_row.options,
        'difficulty', v_row.difficulty,
        'course', v_row.subject,
        'subject', v_row.subject,
        'topic', v_row.topic,
        'selected', v_row.selected_answer,
        'isCorrect', v_row.is_correct,
        'skipped', v_row.skipped,
        'multiplier', v_row.multiplier,
        'points', v_row.points,
        'correctAnswer', v_row.correct_answer,
        'explanation', v_row.explanation,
        'hint', v_row.hint,
        'answeredAt', v_row.answered_at
      );
    END LOOP;
  END IF;

  RETURN v_out;
END;
$$;
REVOKE ALL ON FUNCTION public._arena_review(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public._arena_review(uuid, uuid) TO service_role;  -- inventory proacl: postgres + service_role (R3 static check)

-- 8. Update _arena_create_match_core to use _arena_serve_questions and return availableCount on NO_QUESTIONS.
CREATE OR REPLACE FUNCTION public._arena_create_match_core(
  p_mode text DEFAULT 'duel'::text,
  p_stake integer DEFAULT 0,
  p_opponent_id uuid DEFAULT NULL::uuid,
  p_bot text DEFAULT NULL::text,
  p_practice boolean DEFAULT false,
  p_course text DEFAULT NULL::text
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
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
  v_course text;
  v_subject text;
  v_avail int;
BEGIN
  IF v_user IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); END IF;
  PERFORM public._arena_claim_write();

  v_course := public._arena_course_label(p_course);  -- canonical picker label (T1; helper from v120)
  v_subject := public._arena_course_subject(v_course);
  IF v_subject IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'INVALID_COURSE');
  END IF;

  v_rules := public._arena_rules();
  v_count := coalesce((v_rules ->> 'question_count')::int, 40);
  v_dur := coalesce((v_rules ->> 'duration_seconds')::int, 90);
  SELECT * INTO v_prof FROM public.profiles WHERE id = v_user;
  IF v_prof.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'NO_PROFILE'); END IF;
  IF p_mode <> 'duel' THEN RETURN jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1'); END IF;

  IF v_practice THEN
    IF v_bot IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'PRACTICE_NEEDS_BOT'); END IF;
    IF v_opp IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'PRACTICE_IS_SOLO'); END IF;
    v_stake := 0;
  ELSIF v_bot IS NULL AND v_opp IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'OPPONENT_REQUIRED');
  ELSIF NOT EXISTS (SELECT 1 FROM jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t WHERE t::int = v_stake) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  END IF;

  v_min := greatest(v_stake, 5);
  IF NOT v_practice AND coalesce(v_prof.smart_coins, 0) < v_min THEN
    RETURN jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC', 'balance', coalesce(v_prof.smart_coins, 0), 'minCoins', v_min);
  END IF;
  IF v_bot IS NOT NULL AND v_bot NOT IN ('house', 'apollo', 'zainab') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'INVALID_BOT');
  ELSIF v_bot IS NOT NULL THEN
    v_opp := NULL;
  ELSIF v_opp = v_user THEN
    RETURN jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  END IF;

  PERFORM public._arena_touch_presence(v_user);
  v_locks := array(SELECT DISTINCT unnest(ARRAY[v_user::text, coalesce(v_opp::text, v_user::text)]) ORDER BY 1);
  FOREACH v_lock IN ARRAY v_locks LOOP
    PERFORM pg_advisory_xact_lock(hashtext('arena_user:' || v_lock));
  END LOOP;

  IF v_opp IS NOT NULL THEN
    SELECT * INTO v_opp_prof FROM public.profiles WHERE id = v_opp;
    IF v_opp_prof.id IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND'); END IF;
    IF coalesce(v_opp_prof.smart_coins, 0) < v_min THEN
      RETURN jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC', 'minCoins', v_min);
    END IF;
  END IF;

  SELECT cm.id INTO v_existing
  FROM public.competitive_matches cm
  WHERE cm.format = 'blitz'
    AND cm.status IN ('waiting', 'ready', 'active')
    AND cm.stake = v_stake
    AND cm.opponent_bot IS NOT DISTINCT FROM v_bot
    AND cm.course IS NOT DISTINCT FROM v_course
    AND cm.created_at > now() - interval '10 minutes'
    AND ((cm.creator_id = v_user AND cm.opponent_id IS NOT DISTINCT FROM v_opp)
      OR (v_opp IS NOT NULL AND cm.creator_id = v_opp AND cm.opponent_id = v_user))
  ORDER BY cm.created_at DESC
  LIMIT 1;

  IF v_existing IS NOT NULL THEN
    v_questions := public._arena_serve_questions(
      (SELECT cm.question_ids FROM public.competitive_matches cm WHERE cm.id = v_existing),
      v_course
    );
    IF v_questions IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED'); END IF;
    RETURN jsonb_build_object(
      'ok', true, 'replay', true, 'matchId', v_existing,
      'status', (SELECT cm.status FROM public.competitive_matches cm WHERE cm.id = v_existing),
      'format', 'blitz', 'stake', v_stake, 'practice', v_practice, 'opponentBot', v_bot,
      'questionCount', v_count, 'course', v_course, 'courseSubject', v_subject,
      'balance', coalesce((SELECT smart_coins FROM public.profiles WHERE id = v_user), 0),
      'questions', v_questions
    );
  END IF;

  IF public._arena_in_active_match(v_user) IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH', 'matchId', public._arena_in_active_match(v_user));
  END IF;
  IF v_opp IS NOT NULL AND public._arena_in_active_match(v_opp) IS NOT NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY', 'matchId', public._arena_in_active_match(v_opp));
  END IF;

  v_qids := public._arena_board(v_count, v_course);
  IF v_qids IS NULL THEN
    SELECT count(DISTINCT lower(trim(q.question_text)))::int INTO v_avail
    FROM public.blitz_duel_questions q
    WHERE q.subject = v_subject
      AND q.question_text IS NOT NULL AND trim(q.question_text) <> ''
      AND q.correct_answer IN ('A', 'B', 'C', 'D')
      AND q.options IS NOT NULL AND jsonb_typeof(q.options) = 'object'
      AND length(coalesce(q.options ->> 'A', '')) > 0 AND length(coalesce(q.options ->> 'B', '')) > 0
      AND length(coalesce(q.options ->> 'C', '')) > 0 AND length(coalesce(q.options ->> 'D', '')) > 0;
    RETURN jsonb_build_object(
      'ok', false, 'error', 'NO_QUESTIONS',
      'course', v_course, 'subject', v_subject,
      'availableCount', coalesce(v_avail, 0), 'requiredCount', v_count
    );
  END IF;

  v_questions := public._arena_serve_questions(v_qids, v_course);
  IF v_questions IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED'); END IF;

  v_m := gen_random_uuid();
  v_status := CASE WHEN v_bot IS NOT NULL THEN 'ready' ELSE 'waiting' END;

  BEGIN
    INSERT INTO public.competitive_matches
      (id, match_type, stake, status, framework, format, creator_id, opponent_id, opponent_bot, question_ids, question_count,
       creator_ready, opponent_ready, ready_at, duration_seconds, wager_creator_held, wager_opponent_held, escrow_amount,
       last_seen_creator_at, last_seen_opponent_at, course)
    VALUES
      (v_m, 'duel', v_stake, v_status, 'NMCN', 'blitz', v_user, v_opp, v_bot, v_qids, jsonb_array_length(v_qids),
       true, (v_bot IS NOT NULL), (CASE WHEN v_bot IS NOT NULL THEN now() ELSE NULL END), v_dur,
       (v_stake = 0), (v_stake > 0 AND v_opp IS NOT NULL), 0, now(), (CASE WHEN v_opp IS NOT NULL THEN now() ELSE NULL END), v_course);

    IF v_stake > 0 THEN
      v_res := public._arena_hold(v_m, v_user, v_stake);
      IF NOT coalesce((v_res ->> 'ok')::boolean, false) THEN RAISE EXCEPTION 'ESCROW_CREATOR_FAILED' USING errcode = 'P0001'; END IF;
      IF v_opp IS NOT NULL THEN
        v_res := public._arena_hold(v_m, v_opp, v_stake);
        IF NOT coalesce((v_res ->> 'ok')::boolean, false) THEN RAISE EXCEPTION 'ESCROW_OPPONENT_FAILED' USING errcode = 'P0001'; END IF;
      END IF;
    END IF;

    UPDATE public.competitive_matches
       SET wager_creator_held = (v_stake > 0),
           wager_opponent_held = (v_stake > 0 AND v_opp IS NOT NULL),
           escrow_amount = v_stake * (CASE WHEN v_opp IS NOT NULL THEN 2 ELSE 1 END)
     WHERE id = v_m;
  EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object(
      'ok', false, 'error', 'ESCROW_FAILED',
      'detail', CASE WHEN sqlerrm LIKE '%ESCROW_OPPONENT%' THEN 'OPPONENT_INSUFFICIENT_SC' ELSE 'INSUFFICIENT_SC' END,
      'balance', coalesce((SELECT smart_coins FROM public.profiles WHERE id = v_user), 0)
    );
  END;

  PERFORM public._arena_log(v_m, v_user, 'created', jsonb_build_object(
    'stake', v_stake, 'bot', v_bot, 'opponent', v_opp, 'practice', v_practice,
    'escrow', v_stake * (CASE WHEN v_opp IS NOT NULL THEN 2 ELSE 1 END), 'course', v_course
  ));
  DELETE FROM public.arena_queue WHERE user_id IN (v_user, v_opp);

  RETURN jsonb_build_object(
    'ok', true, 'replay', false, 'matchId', v_m, 'status', v_status, 'format', 'blitz',
    'stake', v_stake, 'practice', v_practice, 'opponentBot', v_bot, 'durationSeconds', v_dur,
    'escrowed', v_stake * (CASE WHEN v_opp IS NOT NULL THEN 2 ELSE 1 END),
    'questionCount', jsonb_array_length(v_qids), 'course', v_course, 'courseSubject', v_subject,
    'balance', coalesce((SELECT smart_coins FROM public.profiles WHERE id = v_user), 0),
    'questions', v_questions
  );
END;
$$;
REVOKE ALL ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_create_match_core(text, integer, uuid, text, boolean, text) TO service_role;

-- 9. Update _arena_resolve to record duration & course metadata in outcome and return settlement.
CREATE OR REPLACE FUNCTION public._arena_resolve(
  p_match_id uuid,
  p_reason   text,
  p_leaver   uuid DEFAULT NULL,
  p_actor    uuid DEFAULT NULL,
  p_force    boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_match_key text;
  v_players uuid[];
  v_p uuid;
  v_bot_id uuid;
  v_s1 jsonb;
  v_s2 jsonb;
  v_score jsonb;
  v_res jsonb;
  v_req uuid;
  v_release int;
  v_oc text;
  v_delta int;
  v_settled boolean;
  v_bal jsonb;
  v_breakdown jsonb := '[]'::jsonb;
  v_winner uuid := NULL;
  v_draw boolean := false;
  v_name text;
  v_opp_id uuid;
  v_status text;
  v_reason text;
  v_settled_count int := 0;
  v_stake int;
  v_completed_at timestamptz;
  v_duration_sec int;
  v_courses_obj jsonb;
  v_course_subject text;
  v_settlement jsonb;
BEGIN
  v_match_key := 'arena_match:' || p_match_id::text;
  PERFORM pg_advisory_xact_lock(hashtext(v_match_key));

  SELECT * INTO v_m FROM public.competitive_matches WHERE id = p_match_id;
  IF v_m.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  END IF;
  v_stake := coalesce(v_m.stake, 0);
  v_course_subject := CASE WHEN v_m.course IS NOT NULL THEN coalesce(public._arena_course_subject(v_m.course), v_m.course) ELSE NULL END;

  -- Terminal replay: stored verdict wins; nothing moves twice.
  IF v_m.status IN ('completed', 'abandoned') THEN
    v_duration_sec := CASE
      WHEN v_m.starts_at IS NOT NULL AND v_m.completed_at IS NOT NULL THEN
        greatest(0, round(extract(epoch FROM (least(v_m.completed_at, coalesce(v_m.ends_at, v_m.completed_at)) - v_m.starts_at)))::int)
      ELSE NULL
    END;
    v_courses_obj := public._arena_match_courses(v_m.question_ids, v_m.course, p_match_id, v_user);
    v_settlement := public._arena_settlement_summary(v_m, v_user);
    RETURN jsonb_build_object(
      'ok', true, 'replay', true, 'matchId', p_match_id,
      'status', v_m.status, 'outcome', v_m.outcome,
      'breakdown', coalesce(v_m.outcome -> 'breakdown', '[]'::jsonb),
      'draw', coalesce((v_m.outcome ->> 'draw')::boolean, false),
      'winnerId', v_m.outcome -> 'winnerId',
      'reason', coalesce(v_m.abandon_reason, v_m.outcome ->> 'reason'),
      'youWon', (v_m.winner_id IS NOT NULL AND v_m.winner_id = v_user),
      'myDelta', coalesce(v_m.outcome -> 'deltas' ->> v_user::text, '0')::int,
      'myOutcome', coalesce(v_m.outcome -> 'outcomes' ->> v_user::text, 'draw'),
      'balance', (SELECT smart_coins FROM public.profiles WHERE id = v_user),
      'course', v_m.course,
      'courseSubject', v_course_subject,
      'coursesPlayed', v_courses_obj -> 'coursesPlayed',
      'courseBreakdown', v_courses_obj -> 'courseBreakdown',
      'createdAt', v_m.created_at,
      'startsAt', v_m.starts_at,
      'endsAt', v_m.ends_at,
      'completedAt', v_m.completed_at,
      'durationSeconds', v_duration_sec,
      'settlement', v_settlement
    );
  END IF;

  IF p_reason = 'time' AND NOT p_force THEN
    IF v_m.starts_at IS NULL THEN
      RETURN jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED');
    END IF;
    IF now() < v_m.ends_at THEN
      RETURN jsonb_build_object(
        'ok', false, 'error', 'BLITZ_NOT_ENDED', 'matchId', p_match_id,
        'endsAt', v_m.ends_at,
        'remainingMs', (extract(epoch FROM (v_m.ends_at - now())) * 1000)::bigint
      );
    END IF;
  END IF;
  IF p_reason IN ('cancel', 'no_show') AND v_m.starts_at IS NOT NULL AND NOT p_force THEN
    RETURN jsonb_build_object('ok', false, 'error', 'MATCH_ALREADY_STARTED');
  END IF;
  IF p_reason IN ('forfeit', 'grace_expired') AND v_m.status NOT IN ('ready', 'active') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FORFEITABLE', 'status', v_m.status);
  END IF;

  v_players := public._arena_players(v_m);
  v_bot_id := CASE WHEN v_m.opponent_bot IS NOT NULL THEN public._arena_bot_id(v_m.opponent_bot) ELSE NULL END;

  IF v_m.opponent_bot IS NOT NULL THEN
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_bot_id);
  ELSE
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_players[2]);
  END IF;

  IF p_reason = 'time' THEN
    IF (v_s1 ->> 'points')::int > (v_s2 ->> 'points')::int THEN
      v_winner := v_players[1];
    ELSIF (v_s1 ->> 'points')::int < (v_s2 ->> 'points')::int THEN
      IF v_m.opponent_bot IS NOT NULL THEN
        v_winner := NULL; v_draw := false;
      ELSE
        v_winner := v_players[2];
      END IF;
    ELSIF (v_s1 ->> 'correct')::int > (v_s2 ->> 'correct')::int THEN
      v_winner := v_players[1];
    ELSIF (v_s1 ->> 'correct')::int < (v_s2 ->> 'correct')::int THEN
      IF v_m.opponent_bot IS NOT NULL THEN
        v_winner := NULL; v_draw := false;
      ELSE
        v_winner := v_players[2];
      END IF;
    ELSE
      v_draw := true;
    END IF;
    v_status := 'completed';
    v_reason := 'time';
  ELSIF p_reason IN ('forfeit', 'grace_expired') THEN
    v_status := 'abandoned';
    v_reason := p_reason;
    -- Forfeit / grace expiry: the non-leaver (if human) is the winner for display if needed
    IF p_leaver IS NOT NULL AND v_m.opponent_id IS NOT NULL THEN
      v_winner := CASE WHEN p_leaver = v_m.creator_id THEN v_m.opponent_id ELSE v_m.creator_id END;
    END IF;
  ELSE
    v_status := 'abandoned';
    v_reason := p_reason;
    v_draw := true;
  END IF;

  FOREACH v_p IN ARRAY v_players LOOP
    v_score := public._arena_score(p_match_id, v_p);
    v_release := 0;
    v_oc := 'draw';

    IF p_reason = 'time' THEN
      IF v_draw THEN
        v_release := v_stake; v_oc := 'draw';
      ELSIF v_winner = v_p THEN
        v_release := v_stake * 2; v_oc := 'win';
      ELSE
        v_release := 0; v_oc := 'loss';
      END IF;
    ELSIF p_reason IN ('forfeit', 'grace_expired') THEN
      IF v_p = p_leaver THEN
        v_release := 0; v_oc := 'loss';
      ELSE
        v_release := v_stake; v_oc := 'draw';
      END IF;
    ELSE
      v_release := v_stake; v_oc := 'draw';
    END IF;

    v_delta := v_release - v_stake;
    v_settled := true;
    v_bal := to_jsonb(coalesce((SELECT p2.smart_coins FROM public.profiles p2 WHERE p2.id = v_p), 0));

    IF v_stake > 0 AND v_release <> 0 THEN
      v_res := public._arena_release(
        p_match_id, v_p, v_release,
        CASE WHEN v_release > v_stake THEN 'arena_win'
             WHEN p_reason IN ('forfeit', 'grace_expired') THEN 'arena_forfeit_refund'
             ELSE 'arena_refund' END,
        CASE WHEN p_reason = 'time' AND v_oc = 'win' THEN 'earn' ELSE 'refund' END,
        jsonb_build_object('stake', v_stake, 'reason', p_reason, 'outcome', v_oc, 'points', v_score -> 'points')
      );
      v_settled := coalesce((v_res ->> 'ok')::boolean, false);
      IF v_settled THEN
        v_bal := to_jsonb(coalesce(
          (v_res ->> 'balanceAfter')::int,
          (SELECT p2.smart_coins FROM public.profiles p2 WHERE p2.id = v_p), 0
        ));
        v_settled_count := v_settled_count + 1;
      END IF;
    END IF;

    IF v_p = v_m.creator_id THEN
      v_opp_id := v_m.opponent_id;
      v_name := public._arena_name(v_m, v_m.opponent_id);
    ELSE
      v_opp_id := v_m.creator_id;
      v_name := public._arena_name(v_m, v_m.creator_id);
    END IF;

    IF v_stake > 0 THEN
      v_req := md5('arena:history:' || p_match_id::text || ':' || v_p::text)::uuid;
      INSERT INTO public.duels
        (user_id, opponent, opponent_id, mode, stake, outcome, delta, transaction_type, client_request_id)
      VALUES
        (v_p, v_name, v_opp_id, v_m.match_type, v_stake, v_oc, v_delta,
         CASE WHEN v_oc = 'win' THEN 'duel_win'
              WHEN v_oc = 'loss' THEN 'duel_loss'
              ELSE 'duel_draw' END, v_req)
      ON CONFLICT (client_request_id) DO NOTHING;
    END IF;

    IF v_stake > 0
       AND v_m.opponent_id IS NOT NULL
       AND coalesce((v_score ->> 'answers')::int, 0) > 0
       AND p_reason = 'time'
       AND (v_s1 ->> 'answers')::int > 0
       AND (v_s2 ->> 'answers')::int > 0 THEN
      INSERT INTO public.competitive_stats
        (user_id, competitive_matches, competitive_wins,
         one_v_one_matches, one_v_one_wins,
         three_v_three_matches, three_v_three_wins,
         last_match_at, updated_at)
      VALUES
        (v_p, 1, CASE WHEN v_oc = 'win' THEN 1 ELSE 0 END,
         CASE WHEN v_m.match_type = 'duel' THEN 1 ELSE 0 END,
         CASE WHEN v_m.match_type = 'duel' AND v_oc = 'win' THEN 1 ELSE 0 END,
         CASE WHEN v_m.match_type = 'triple' THEN 1 ELSE 0 END,
         CASE WHEN v_m.match_type = 'triple' AND v_oc = 'win' THEN 1 ELSE 0 END,
         now(), now())
      ON CONFLICT (user_id) DO UPDATE SET
        competitive_matches   = public.competitive_stats.competitive_matches + 1,
        competitive_wins      = public.competitive_stats.competitive_wins + (CASE WHEN v_oc = 'win' THEN 1 ELSE 0 END),
        one_v_one_matches     = public.competitive_stats.one_v_one_matches + (CASE WHEN v_m.match_type = 'duel' THEN 1 ELSE 0 END),
        one_v_one_wins        = public.competitive_stats.one_v_one_wins + (CASE WHEN v_m.match_type = 'duel' AND v_oc = 'win' THEN 1 ELSE 0 END),
        three_v_three_matches = public.competitive_stats.three_v_three_matches + (CASE WHEN v_m.match_type = 'triple' THEN 1 ELSE 0 END),
        three_v_three_wins    = public.competitive_stats.three_v_three_wins + (CASE WHEN v_m.match_type = 'triple' AND v_oc = 'win' THEN 1 ELSE 0 END),
        last_match_at = now(),
        updated_at = now();
    END IF;

    PERFORM public.refresh_duel_risk(v_p);

    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', v_p, 'name', public._arena_name(v_m, v_p), 'result', v_oc,
      'delta', v_delta, 'stake', v_stake,
      'settled', v_settled, 'balance', v_bal,
      'points', v_score -> 'points', 'correct', v_score -> 'correct',
      'incorrect', v_score -> 'incorrect', 'skipped', v_score -> 'skipped',
      'answers', v_score -> 'answers'
    );
  END LOOP;

  IF p_reason IN ('forfeit', 'grace_expired') AND p_leaver IS NOT NULL THEN
    PERFORM public._arena_treasury(p_match_id, v_stake, 'arena_forfeit_pool');
  END IF;

  IF v_bot_id IS NOT NULL THEN
    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', NULL,
      'name', public._arena_name(v_m, NULL),
      'isBot', true,
      'result', CASE WHEN v_winner IS NULL AND NOT v_draw THEN 'win' WHEN v_draw THEN 'draw' ELSE 'loss' END,
      'delta', 0, 'stake', 0,
      'settled', true,
      'points', v_s2 -> 'points', 'correct', v_s2 -> 'correct',
      'incorrect', v_s2 -> 'incorrect', 'skipped', v_s2 -> 'skipped',
      'answers', v_s2 -> 'answers'
    );
  END IF;

  v_completed_at := now();
  v_duration_sec := CASE
    WHEN v_m.starts_at IS NOT NULL THEN
      greatest(0, round(extract(epoch FROM (least(v_completed_at, coalesce(v_m.ends_at, v_completed_at)) - v_m.starts_at)))::int)
    ELSE NULL
  END;

  UPDATE public.competitive_matches
     SET status = v_status,
         completed_at = v_completed_at,
         winner_id = v_winner,
         wager_released = true,
         abandoned_by = CASE WHEN p_reason IN ('forfeit', 'grace_expired') THEN p_leaver ELSE NULL END,
         abandon_reason = CASE WHEN v_status = 'abandoned' THEN p_reason ELSE NULL END,
         outcome = jsonb_build_object(
           'status', v_status, 'reason', p_reason, 'format', 'blitz',
           'winnerId', v_winner, 'draw', v_draw,
           'stake', v_stake,
           'course', v_m.course,
           'courseSubject', v_course_subject,
           'durationSeconds', v_duration_sec,
           'completedAt', v_completed_at,
           'breakdown', v_breakdown,
           'deltas', (
             SELECT jsonb_object_agg(b ->> 'playerId', b ->> 'delta')
             FROM jsonb_array_elements(v_breakdown) b
             WHERE (b ->> 'playerId') IS NOT NULL
           ),
           'outcomes', (
             SELECT jsonb_object_agg(b ->> 'playerId', b ->> 'result')
             FROM jsonb_array_elements(v_breakdown) b
             WHERE (b ->> 'playerId') IS NOT NULL
           )
         )
   WHERE id = p_match_id
     AND status IN ('waiting', 'ready', 'active');

  -- Re-read updated match row for authoritative settlement summary
  SELECT * INTO v_m FROM public.competitive_matches WHERE id = p_match_id;
  v_courses_obj := public._arena_match_courses(v_m.question_ids, v_m.course, p_match_id, v_user);
  v_settlement := public._arena_settlement_summary(v_m, v_user);

  PERFORM public._arena_log(p_match_id, p_actor, 'settled', jsonb_build_object(
    'reason', p_reason, 'leaver', p_leaver, 'draw', v_draw, 'winner', v_winner,
    'stake', v_stake, 'players_settled', v_settled_count
  ));

  RETURN jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'status', v_status, 'reason', p_reason,
    'draw', v_draw, 'winnerId', v_winner, 'stake', v_stake,
    'youWon', (v_winner = v_user AND v_user IS NOT NULL),
    'myDelta', coalesce((SELECT (b ->> 'delta')::int FROM jsonb_array_elements(v_breakdown) b WHERE b ->> 'playerId' = v_user::text), 0),
    'myOutcome', coalesce((SELECT b ->> 'result' FROM jsonb_array_elements(v_breakdown) b WHERE b ->> 'playerId' = v_user::text), 'draw'),
    'balance', (SELECT smart_coins FROM public.profiles WHERE id = v_user),
    'breakdown', v_breakdown,
    'course', v_m.course,
    'courseSubject', v_course_subject,
    'coursesPlayed', v_courses_obj -> 'coursesPlayed',
    'courseBreakdown', v_courses_obj -> 'courseBreakdown',
    'createdAt', v_m.created_at,
    'startsAt', v_m.starts_at,
    'endsAt', v_m.ends_at,
    'completedAt', v_completed_at,
    'durationSeconds', v_duration_sec,
    'settlement', v_settlement
  );
END;
$$;
REVOKE ALL ON FUNCTION public._arena_resolve(uuid, text, uuid, uuid, boolean) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public._arena_resolve(uuid, text, uuid, uuid, boolean) TO service_role;  -- inventory proacl: postgres + service_role (R3 static check)

-- 10. Update arena_state to return complete authoritative match, timestamps, coursesPlayed, answeredAt, settlement & review.
CREATE OR REPLACE FUNCTION public.arena_state(p_match_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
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
  v_course_subject text;
  v_courses_obj jsonb;
  v_settlement jsonb;
  v_duration_sec int;
BEGIN
  IF v_user IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  END IF;
  PERFORM public._arena_claim_write();
  PERFORM public._arena_sweep();
  PERFORM public._arena_touch_presence(v_user);

  SELECT * INTO v_m FROM public.competitive_matches WHERE id = p_match_id;
  IF v_m.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  END IF;
  IF NOT (v_m.creator_id = v_user OR v_m.opponent_id = v_user) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  END IF;

  v_rules := public._arena_rules();
  v_questions := public._arena_serve_questions(v_m.question_ids, v_m.course);
  IF v_questions IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  END IF;

  v_bot_id := CASE WHEN v_m.opponent_bot IS NOT NULL THEN public._arena_bot_id(v_m.opponent_bot) ELSE NULL END;
  v_opp_live := CASE WHEN v_m.creator_id = v_user THEN v_m.opponent_id ELSE v_m.creator_id END;

  v_my_answers := (
    SELECT coalesce(jsonb_agg(
      jsonb_build_object(
        'index', a.question_index,
        'selected', a.selected_answer,
        'isCorrect', a.is_correct,
        'multiplier', a.multiplier,
        'points', a.points,
        'skipped', a.skipped,
        'answeredAt', a.answered_at
      )
      ORDER BY a.question_index), '[]'::jsonb)
    FROM public.competitive_match_answers a
    WHERE a.match_id = p_match_id AND a.player_id = v_user
  );

  v_opp_answers := (
    SELECT coalesce(jsonb_agg(
      jsonb_build_object(
        'index', a.question_index,
        'selected', a.selected_answer,
        'isCorrect', a.is_correct,
        'multiplier', a.multiplier,
        'points', a.points,
        'skipped', a.skipped,
        'answeredAt', a.answered_at
      )
      ORDER BY a.question_index), '[]'::jsonb)
    FROM public.competitive_match_answers a
    WHERE a.match_id = p_match_id
      AND a.player_id = coalesce(v_opp_live, v_bot_id)
  );

  v_opp_score := public._arena_score(p_match_id, coalesce(v_opp_live, v_bot_id));

  v_remaining := CASE WHEN v_m.starts_at IS NULL THEN NULL
    ELSE greatest(0, (extract(epoch FROM (v_m.ends_at - now())) * 1000)::bigint) END;

  v_flow := public._arena_flow_state(v_m.flow_events, v_user);
  IF v_m.starts_at IS NOT NULL AND v_m.ends_at IS NOT NULL THEN
    v_elapsed_ms := greatest(
      0,
      least(
        ((extract(epoch FROM (now() - v_m.starts_at))) * 1000)::bigint,
        greatest(0, (extract(epoch FROM (v_m.ends_at - v_m.starts_at)) * 1000)::bigint)
      )
    );
  END IF;
  v_flow_on := public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed_ms);

  -- Answer key is released ONLY once the match is terminal.
  v_review := public._arena_review(p_match_id, v_user);
  v_course_subject := CASE WHEN v_m.course IS NOT NULL THEN coalesce(public._arena_course_subject(v_m.course), v_m.course) ELSE NULL END;
  v_courses_obj := public._arena_match_courses(v_m.question_ids, v_m.course, p_match_id, v_user);
  v_settlement := public._arena_settlement_summary(v_m, v_user);
  v_duration_sec := CASE
    WHEN v_m.starts_at IS NOT NULL AND v_m.completed_at IS NOT NULL THEN
      greatest(0, round(extract(epoch FROM (least(v_m.completed_at, coalesce(v_m.ends_at, v_m.completed_at)) - v_m.starts_at)))::int)
    ELSE NULL
  END;

  RETURN jsonb_build_object(
    'ok', true,
    'matchId', v_m.id,
    'status', v_m.status,
    'mode', v_m.match_type,
    'format', 'blitz',
    'stake', coalesce(v_m.stake, 0),
    'practice', (coalesce(v_m.stake, 0) = 0),
    'framework', 'NMCN',
    'course', v_m.course,
    'courseSubject', v_course_subject,
    'coursesPlayed', v_courses_obj -> 'coursesPlayed',
    'courseBreakdown', v_courses_obj -> 'courseBreakdown',
    'questionCount', v_m.question_count,
    'myUserId', v_user,
    'myDisplayName', public._arena_name(v_m, v_user),
    'opponentUserId', v_opp_live,
    'opponentBot', v_m.opponent_bot,
    'opponentName', public._arena_name(v_m, v_opp_live),
    'opponentIsBot', (v_m.opponent_bot IS NOT NULL),
    'escrowed', coalesce(v_m.escrow_amount, 0),
    'balance', (SELECT smart_coins FROM public.profiles WHERE id = v_user),
    'creatorReady', v_m.creator_ready,
    'opponentReady', v_m.opponent_ready,
    'createdAt', v_m.created_at,
    'startsAt', v_m.starts_at,
    'endsAt', v_m.ends_at,
    'completedAt', v_m.completed_at,
    'durationSeconds', v_duration_sec,
    'remainingMs', v_remaining,
    'graceSeconds', coalesce((v_rules ->> 'grace_seconds')::int, 15),
    'opponentDisconnected', (v_m.opponent_id IS NOT NULL AND v_m.disconnected_opponent_at IS NOT NULL),
    'canCancel', (v_m.creator_id = v_user AND v_m.starts_at IS NULL),
    'canForfeit', (v_m.status IN ('ready', 'active')),
    'myScore', public._arena_score(p_match_id, v_user),
    'opponentScore', v_opp_score,
    'flowActive', coalesce((v_flow ->> 'active')::boolean, false),
    'pace', coalesce((v_flow ->> 'pace')::integer, 6),
    'flowOnMs', coalesce(v_flow_on, 0),
    'myAnswers', v_my_answers,
    'opponentAnswers', v_opp_answers,
    'questions', v_questions,
    'review', v_review,
    'outcome', v_m.outcome,
    'winnerId', v_m.winner_id,
    'draw', coalesce((v_m.outcome ->> 'draw')::boolean, false),
    'youWon', (v_m.winner_id IS NOT NULL AND v_m.winner_id = v_user),
    'reason', coalesce(v_m.abandon_reason, v_m.outcome ->> 'reason'),
    'abandonReason', v_m.abandon_reason,
    'settlement', v_settlement
  );
END;
$$;
REVOKE ALL ON FUNCTION public.arena_state(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_state(uuid) TO authenticated, service_role;

-- 11. Authoritative Match History RPC with matchId so past matches open directly into Results.
CREATE OR REPLACE FUNCTION public.arena_history(p_limit integer DEFAULT 10)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_lim integer := least(greatest(coalesce(p_limit, 10), 1), 30);
  v_matches jsonb;
BEGIN
  IF v_user IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  END IF;

  SELECT coalesce(jsonb_agg(row_obj ORDER BY sort_at DESC), '[]'::jsonb)
    INTO v_matches
  FROM (
    SELECT
      coalesce(cm.completed_at, cm.created_at) AS sort_at,
      jsonb_build_object(
        'matchId', cm.id,
        'course', cm.course,
        'courseSubject', CASE WHEN cm.course IS NOT NULL THEN coalesce(public._arena_course_subject(cm.course), cm.course) ELSE 'NMCN General' END,
        'stake', coalesce(cm.stake, 0),
        'practice', (coalesce(cm.stake, 0) = 0),
        'status', cm.status,
        'reason', coalesce(cm.abandon_reason, cm.outcome ->> 'reason'),
        'outcome', coalesce(cm.outcome -> 'outcomes' ->> v_user::text, CASE WHEN cm.winner_id = v_user THEN 'win' WHEN coalesce((cm.outcome ->> 'draw')::boolean, false) THEN 'draw' ELSE 'loss' END),
        'delta', coalesce((cm.outcome -> 'deltas' ->> v_user::text)::integer, 0),
        'myPoints', coalesce((SELECT (b ->> 'points')::integer FROM jsonb_array_elements(coalesce(cm.outcome -> 'breakdown', '[]'::jsonb)) b WHERE b ->> 'playerId' = v_user::text LIMIT 1), 0),
        'oppPoints', coalesce((SELECT (b ->> 'points')::integer FROM jsonb_array_elements(coalesce(cm.outcome -> 'breakdown', '[]'::jsonb)) b WHERE coalesce(b ->> 'playerId', '') <> v_user::text LIMIT 1), 0),
        'opponentId', CASE WHEN cm.creator_id = v_user THEN cm.opponent_id ELSE cm.creator_id END,
        'opponentName', public._arena_name(cm, CASE WHEN cm.creator_id = v_user THEN cm.opponent_id ELSE cm.creator_id END),
        'opponentIsBot', (cm.opponent_bot IS NOT NULL),
        'createdAt', cm.created_at,
        'completedAt', cm.completed_at,
        'durationSeconds', CASE
          WHEN cm.starts_at IS NOT NULL AND cm.completed_at IS NOT NULL THEN
            greatest(0, round(extract(epoch FROM (least(cm.completed_at, coalesce(cm.ends_at, cm.completed_at)) - cm.starts_at)))::integer)
          ELSE NULL
        END
      ) AS row_obj
    FROM public.competitive_matches cm
    WHERE (cm.creator_id = v_user OR cm.opponent_id = v_user)
      AND cm.status IN ('completed', 'abandoned')
    ORDER BY coalesce(cm.completed_at, cm.created_at) DESC
    LIMIT v_lim
  ) sub;

  RETURN jsonb_build_object('ok', true, 'matches', v_matches);
END;
$$;
REVOKE ALL ON FUNCTION public.arena_history(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.arena_history(integer) TO authenticated, service_role;

-- 12. Hardening assertions: 1 overload per function, anon revoked, blitz_duel_* untouched.
DO $$
DECLARE
  v_name text;
  v_count int;
  v_diff int;
BEGIN
  FOREACH v_name IN ARRAY ARRAY[
    '_arena_course_subject',
    'arena_courses',
    '_arena_board',
    '_arena_serve_questions',
    '_arena_match_courses',
    '_arena_settlement_summary',
    '_arena_review',
    '_arena_create_match_core',
    '_arena_resolve',
    'arena_state',
    'arena_history'
  ] LOOP
    SELECT count(*) INTO v_count
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname = v_name;
    IF v_count <> 1 THEN
      RAISE EXCEPTION 'v121: % has % overloads (expected 1)', v_name, v_count;
    END IF;
    IF has_function_privilege(
      'anon',
      (SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.proname = v_name LIMIT 1),
      'EXECUTE'
    ) THEN
      RAISE EXCEPTION 'v121: anon can execute %', v_name;
    END IF;
  END LOOP;

  SELECT count(*) INTO v_diff
  FROM pg_catalog.pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname LIKE 'blitz\_duel\_%' ESCAPE '\'
    AND NOT EXISTS (
      SELECT 1 FROM _v121_blitz_before b
      WHERE b.oid = p.oid AND b.def_md5 = md5(pg_get_functiondef(p.oid)) AND b.proacl = p.proacl::text
    );
  IF v_diff <> 0 THEN
    RAISE EXCEPTION 'v121: % blitz_duel_* function(s) changed', v_diff;
  END IF;
END $$;

NOTIFY pgrst, 'reload schema';

COMMIT;
