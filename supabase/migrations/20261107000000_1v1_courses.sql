-- SUPERSEDED by scripts/migration-v119, scripts/migration-v120-arena-1v1-bank-functions.sql, and scripts/migration-v121-arena-results-and-pool.sql. DO NOT APPLY. Any tooling that applies supabase/migrations must skip this file; it is incompatible with the v119-v121 live/apply path.
-- 1v1 courses: board + grading read blitz_duel_questions filtered by subject=course.
-- NOT APPLIED. Test on a second free Supabase project first.
-- Before applying, rebase arena_enqueue / arena_create_match bodies against
-- live pg_get_functiondef (they evolved in v64/v86/v107); this file carries
-- the course column + board + grading + queue-key changes.
BEGIN;

ALTER TABLE public.competitive_matches ADD COLUMN IF NOT EXISTS course text;
COMMENT ON COLUMN public.competitive_matches.course IS '1v1 course (Pharmacology|FON|Medsurg|Anatomy|Reproductive Health). Null = legacy NMCN board.';

CREATE INDEX IF NOT EXISTS idx_cm_course ON public.competitive_matches(course, created_at DESC);

-- COURSE -> blitz_duel_questions.subject (single mapping place).
-- Old seeded values are included so no UPDATE is needed:
--   Pharmacology -> 'Pharmacology'
--   FON -> 'Foundation of Nursing'
--   Medsurg -> 'Medsurg' (new filename-mapped) + 'Medical-Surgical Nursing' (old)
--   Anatomy -> 'Anatomy & Physiology'
--   Reproductive Health -> 'Reproductive Health and Maternity Nursing'
CREATE OR REPLACE FUNCTION public._arena_board(p_count int DEFAULT 40, p_course text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_ids text[];
  v_subjects text[];
BEGIN
  -- Map course (or legacy null) to bank subject values. Legacy null = old NMCN
  -- pool is NOT used any more; null falls back to Pharmacology to stay fail-closed.
  v_subjects := CASE p_course
    WHEN 'Pharmacology' THEN ARRAY['Pharmacology']
    WHEN 'FON' THEN ARRAY['FON','Foundation of Nursing']
    WHEN 'Medsurg' THEN ARRAY['Medsurg','Medical-Surgical Nursing']
    WHEN 'Anatomy' THEN ARRAY['Anatomy','Anatomy & Physiology']
    WHEN 'Reproductive Health' THEN ARRAY['Reproductive Health','Reproductive Health and Maternity Nursing']
    ELSE ARRAY['Pharmacology']
  END;
  v_ids := array(
    SELECT z.id FROM (
      SELECT c.id, c.diff_rank,
             (floor(random()*1000000000))::int AS sub_key,
             (floor(random()*1000000000))::int AS within_subject,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.id) AS rn_by_diff
      FROM (
        SELECT q.id, CASE lower(coalesce(q.difficulty,''))
          WHEN 'easy' THEN 0 WHEN 'moderate' THEN 1 WHEN 'hard' THEN 2 WHEN 'expert' THEN 3 ELSE 0 END AS diff_rank
        FROM public.blitz_duel_questions q
        WHERE q.subject = ANY(v_subjects)
          AND q.question_text IS NOT NULL AND q.correct_answer IS NOT NULL
          AND q.options IS NOT NULL AND jsonb_typeof(q.options)='object'
      ) c
    ) z
    LEFT JOIN (SELECT t.fill_rank, t.want FROM (VALUES (0,8),(1,12),(2,12),(3,8)) AS t(fill_rank,want)) t ON t.fill_rank=z.diff_rank
    ORDER BY (CASE WHEN z.rn_by_diff <= coalesce(t.want,0) THEN 0 ELSE 1 END), z.sub_key, z.within_subject
    LIMIT p_count
  );
  IF v_ids IS NULL OR COALESCE(array_length(v_ids,1),0) < 4 THEN RETURN NULL; END IF;
  RETURN (SELECT coalesce(jsonb_agg(x.id::text ORDER BY x.ord),'[]'::jsonb) FROM unnest(v_ids) WITH ORDINALITY AS x(id,ord));
END;
$$;

-- arena_answer grading: read the key from blitz_duel_questions (same table as board).
-- Based on migration-v63 arena_answer; only the correct_answer lookup changes.
CREATE OR REPLACE FUNCTION public.arena_answer(p_match_id uuid, p_question_index int, p_selected text, p_skipped boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_qid text; v_correct text; v_is_correct boolean := false; v_points int := 0; v_mult int := 1; v_skip boolean := coalesce(p_skipped,false) OR p_selected IS NULL;
  v_first boolean := false; v_inserted boolean; v_bot_turn jsonb;
BEGIN
  IF v_user IS NULL THEN RETURN jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); END IF;
  PERFORM public._arena_claim_write();
  SELECT * INTO v_m FROM public.competitive_matches WHERE id=p_match_id;
  IF v_m.id IS NULL THEN RETURN jsonb_build_object('ok',false,'error','MATCH_NOT_FOUND'); END IF;
  IF NOT (v_m.creator_id=v_user OR v_m.opponent_id=v_user) THEN RETURN jsonb_build_object('ok',false,'error','NOT_YOUR_MATCH'); END IF;
  IF v_m.status<>'active' THEN RETURN jsonb_build_object('ok',false,'error','MATCH_NOT_ACTIVE','status',v_m.status); END IF;
  IF v_m.starts_at IS NULL OR now()>v_m.ends_at THEN RETURN jsonb_build_object('ok',false,'error','MATCH_EXPIRED'); END IF;
  IF p_question_index<0 OR p_question_index>=v_m.question_count THEN RETURN jsonb_build_object('ok',false,'error','INVALID_QUESTION_INDEX'); END IF;
  IF NOT v_skip THEN
    v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);
    SELECT q.correct_answer INTO v_correct FROM public.blitz_duel_questions q WHERE q.id=v_qid;
    IF v_correct IS NULL THEN RETURN jsonb_build_object('ok',false,'error','NO_ANSWER_KEY'); END IF;
    -- blitz bank correct_answer is a letter A-D; arena selected is option text.
    -- Resolve via options object (mirrors seed toLetter inverse).
    v_is_correct := (p_selected = v_correct)
      OR (v_correct IN ('A','B','C','D') AND p_selected = (SELECT q.options->>v_correct FROM public.blitz_duel_questions q WHERE q.id=v_qid));
    v_points := CASE WHEN v_is_correct THEN v_mult ELSE 0 END;
  END IF;
  BEGIN
    INSERT INTO public.competitive_match_answers (match_id, player_id, question_index, selected_answer, is_correct, multiplier, points, skipped, is_bot)
    VALUES (p_match_id, v_user, p_question_index, CASE WHEN v_skip THEN NULL ELSE p_selected END, v_is_correct, v_mult, v_points, v_skip, false)
    ON CONFLICT (match_id, player_id, question_index) DO NOTHING RETURNING true INTO v_inserted;
    v_first := coalesce(v_inserted,false);
  EXCEPTION WHEN unique_violation THEN v_first := false;
  END;
  IF NOT v_first THEN
    SELECT a.is_correct, a.points, a.skipped INTO v_is_correct, v_points, v_skip FROM public.competitive_match_answers a WHERE a.match_id=p_match_id AND a.player_id=v_user AND a.question_index=p_question_index;
  END IF;
  v_bot_turn := public._arena_bot_turn(p_match_id, p_question_index);
  PERFORM public._arena_log(p_match_id, v_user, 'answered', jsonb_build_object('index',p_question_index,'points',v_points,'skipped',v_skip));
  RETURN jsonb_build_object('ok',true,'matchId',p_match_id,'questionIndex',p_question_index,'isCorrect',v_is_correct,'skipped',v_skip,'points',v_points,'replay',NOT v_first,'myScore',public._arena_score(p_match_id,v_user),'botTurn',v_bot_turn,'remainingMs',(extract(epoch FROM (v_m.ends_at-now()))*1000)::bigint);
END;
$$;

-- _arena_bot_turn still reads public.questions (v63:1010) — re-point it to
-- blitz_duel_questions in the same rebase pass, or bot grading fails with
-- NO_ANSWER_KEY on blitz boards.
CREATE OR REPLACE FUNCTION public._arena_bot_turn(p_match_id uuid, p_question_index int)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_bot uuid; v_skill numeric; v_qid text; v_key text; v_opts jsonb; v_correct boolean := false; v_points int := 0; v_mult int := 1;
BEGIN
  SELECT public._arena_bot_id(opponent_bot) INTO v_bot FROM public.competitive_matches WHERE id=p_match_id;
  IF v_bot IS NULL THEN RETURN null; END IF;
  SELECT skill INTO v_skill FROM public._arena_bot_state((SELECT opponent_bot FROM public.competitive_matches WHERE id=p_match_id));
  v_qid := jsonb_array_element_text((SELECT question_ids FROM public.competitive_matches WHERE id=p_match_id), p_question_index);
  SELECT correct_answer, options INTO v_key, v_opts FROM public.blitz_duel_questions WHERE id=v_qid;
  v_correct := v_key IS NOT NULL AND random()::numeric < coalesce(v_skill, 0.55);
  IF v_correct THEN v_points := v_mult; END IF;
  IF p_question_index = ((SELECT question_count FROM public.competitive_matches WHERE id=p_match_id) / 2) THEN v_mult := 2; v_points := CASE WHEN v_correct THEN 2 ELSE 0 END; END IF;
  INSERT INTO public.competitive_match_answers (match_id, player_id, question_index, selected_answer, is_correct, multiplier, points, skipped, is_bot)
  VALUES (p_match_id, v_bot, p_question_index, CASE WHEN v_correct THEN (v_opts->>v_key) ELSE '' END, v_correct, v_mult, v_points, false, true)
  ON CONFLICT (match_id, player_id, question_index) DO NOTHING;
  RETURN jsonb_build_object('index', p_question_index, 'isCorrect', v_correct, 'points', v_points);
END;
$$;

-- Cleanup: delete finished boards/matches older than 24h (answers cascade).
CREATE OR REPLACE FUNCTION public._arena_cleanup()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  DELETE FROM public.competitive_matches WHERE status IN ('completed','abandoned') AND created_at < now() - interval '24 hours';
END;
$$;
-- Schedule: call _arena_cleanup() from existing traffic-driven _arena_sweep(),
-- and/or one daily pg_cron job (v114 proved pg_cron available live):
-- SELECT cron.schedule('arena-cleanup-daily','17 3 * * *','SELECT public._arena_cleanup()');
-- Only one scheduler is needed. No new realtime, no Edge Function.

COMMIT;
