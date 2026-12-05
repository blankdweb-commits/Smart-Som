CREATE OR REPLACE FUNCTION public._arena_review(p_match_id uuid, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_m public.competitive_matches%rowtype;
  v_out jsonb := '[]'::jsonb;
  v_row record;
begin
  select * into v_m from public.competitive_matches where id = p_match_id;
  -- Fail closed: nothing about the answer key leaves before the match ends.
  if v_m.id is null or v_m.status not in ('completed', 'abandoned') then
    return null;
  end if;

  for v_row in
    select q.id::text as id, q.question_text, q.options, q.correct_answer,
           q.explanation, q.hint, q.difficulty,
           a.question_index, a.selected_answer, a.is_correct, a.multiplier,
           a.points, a.skipped
    from public.competitive_match_answers a
    join public.questions q
      on q.id::text = jsonb_array_element_text(v_m.question_ids, a.question_index)
    where a.match_id = p_match_id and a.player_id = p_user
    order by a.question_index
  loop
    v_out := v_out || jsonb_build_object(
      'index', v_row.question_index,
      'question', v_row.question_text,
      'options', v_row.options,
      'difficulty', v_row.difficulty,
      'selected', v_row.selected_answer,
      'isCorrect', v_row.is_correct,
      'skipped', v_row.skipped,
      'multiplier', v_row.multiplier,
      'points', v_row.points,
      'correctAnswer', v_row.correct_answer,
      'explanation', v_row.explanation,
      'hint', v_row.hint);
  end loop;

  return v_out;
end;
$function$
