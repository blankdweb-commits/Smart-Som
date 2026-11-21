-- Rollback for 20261107000000_1v1_courses.sql (NOT APPLIED).
-- Restores _arena_board to the public.questions NMCN version and drops new
-- objects. arena_answer/arena_enqueue/arena_create_match signatures in this
-- draft were NOT changed beyond board/grading, so no signature restore is
-- needed here; if you rebase enqueue/create against live dumps, append the
-- exact pg_get_functiondef bodies captured before applying.
BEGIN;
DROP FUNCTION IF EXISTS public._arena_cleanup();
DROP FUNCTION IF EXISTS public._arena_board(int, text);
-- Recreate original _arena_board from migration-v63 (excerpted).
CREATE OR REPLACE FUNCTION public._arena_board(p_count int DEFAULT 40)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_ids text[];
BEGIN
  v_ids := array(
    SELECT z.id FROM (
      SELECT c.id, c.diff_rank,
             (floor(random()*1000000000))::int AS sub_key,
             (floor(random()*1000000000))::int AS within_subject,
             row_number() OVER (PARTITION BY c.diff_rank ORDER BY c.id) AS rn_by_diff
      FROM (
        SELECT q.id, CASE lower(coalesce(q.difficulty,''))
          WHEN 'easy' THEN 0 WHEN 'moderate' THEN 1 WHEN 'hard' THEN 2 WHEN 'expert' THEN 3 ELSE 0 END AS diff_rank
        FROM public.questions q
        WHERE q.exam_framework='NMCN' AND q.is_active AND q.question_text IS NOT NULL AND q.correct_answer IS NOT NULL
          AND q.options IS NOT NULL AND jsonb_typeof(q.options)='array' AND jsonb_array_length(q.options)>=2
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
DROP INDEX IF EXISTS public.idx_cm_course;
ALTER TABLE public.competitive_matches DROP COLUMN IF EXISTS course;
COMMIT;
