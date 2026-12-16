-- v125 - Live arena board draw: fresh 8/12/12/8 per match (legacy 1-arg board)
--
-- The 1-arg _arena_board on LIVE ranks candidates per difficulty tier by id
-- (row_number() over (partition by diff_rank order by c.id)) and then
-- prioritises rn_by_diff <= quota. The quota pool is exactly the board size
-- (8 + 12 + 12 + 8 = 40 = LIMIT), so every match received the SAME 40
-- questions; random() only shuffled their order.
--
-- This version ranks each tier by a fresh random key per call, so every match
-- draws a new random 8/12/12/8 board. Everything else is unchanged from the
-- live definition (public.questions source, NMCN filter, the < 4 guard).
--
-- Companion: migration-v124-arena-board-random-draw.sql fixes the v121
-- 2-arg board (1v1 bank). v121 replaces _arena_board, so v124 must be
-- re-applied AFTER v121 if the 1v1-bank arena is ever deployed to LIVE.

BEGIN;

CREATE OR REPLACE FUNCTION public._arena_board(p_count integer DEFAULT 40)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_ids text[];
  v_need integer := greatest(coalesce(p_count, 40), 4);
BEGIN
  v_ids := array(
    SELECT z.id
    FROM (
      SELECT c.id,
             c.diff_rank,
             c.rand_key,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.rand_key) AS rn_random
      FROM (
        SELECT q.id,
               CASE lower(coalesce(q.difficulty, ''))
                 WHEN 'easy' THEN 0
                 WHEN 'moderate' THEN 1
                 WHEN 'medium' THEN 1
                 WHEN 'hard' THEN 2
                 WHEN 'expert' THEN 3
                 ELSE 0
               END AS diff_rank,
               random() AS rand_key
        FROM public.questions q
        WHERE q.exam_framework = 'NMCN'
          AND q.is_active
          AND q.question_text IS NOT NULL
          AND q.correct_answer IS NOT NULL
          AND q.options IS NOT NULL
          AND jsonb_typeof(q.options) = 'array'
          AND jsonb_array_length(q.options) >= 2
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

  IF v_ids IS NULL OR array_length(v_ids, 1) < 4 THEN
    RETURN NULL;
  END IF;

  RETURN (
    SELECT coalesce(jsonb_agg(x.id::text ORDER BY x.ord), '[]'::jsonb)
    FROM unnest(v_ids) WITH ORDINALITY AS x(id, ord)
  );
END;
$$;

REVOKE ALL ON FUNCTION public._arena_board(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public._arena_board(integer) TO service_role;

COMMIT;
