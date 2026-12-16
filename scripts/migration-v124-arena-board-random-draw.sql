-- v124 - Arena board draw: fresh random 8/12/12/8 per match
--
-- The v121 _arena_board ranked candidates per difficulty tier by id
-- (row_number() over (partition by diff_rank order by c.id)) and then
-- prioritised rn_by_diff <= quota. The quota pool is exactly the board size
-- (8 + 12 + 12 + 8 = 40 = LIMIT), so every match for a course received the
-- SAME 40 questions; random() only shuffled their order.
--
-- This version ranks each tier by a fresh random key per call, so every match
-- draws a new random 8/12/12/8 board. The board is still drawn ONCE and stored
-- on the shared match row (competitive_matches.question_ids), so both players
-- in a 1v1 always receive the identical questions in the identical order.
--
-- Source stays public.blitz_duel_questions ONLY (the 1v1 bank). Same
-- signature (integer, text) -> CREATE OR REPLACE, no overload.

BEGIN;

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
      SELECT c.id, c.diff_rank, c.rand_key,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.rand_key) AS rn_random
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
          random() AS rand_key,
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
    ORDER BY
      (CASE WHEN z.rn_random <= coalesce(t.want, 0) THEN 0 ELSE 1 END),
      greatest(z.rn_random - coalesce(t.want, 0), 0),
      z.rand_key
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

COMMIT;
