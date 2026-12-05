CREATE OR REPLACE FUNCTION public._cm_serve_questions(p_ids jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_out jsonb := '[]'::jsonb;
  v_ids text[];
  v_row record;
  v_i int := 0;
begin
  v_ids := (select array_agg(v) from jsonb_array_elements_text(p_ids) v);
  if v_ids is null or array_length(v_ids, 1) = 0 then
    return null;
  end if;

  for v_row in
    select q.id::text as id, q.difficulty, q.question_type, q.question_text, q.options
    from public.questions q
    where q.id::text = any(v_ids)
      and q.exam_framework = 'NMCN'
      and q.is_active
      and q.question_text is not null
      and q.correct_answer is not null
      and q.options is not null
      and jsonb_typeof(q.options) = 'array'
      and jsonb_array_length(q.options) >= 2
    order by array_position(v_ids, q.id::text)
  loop
    v_out := v_out || jsonb_build_object(
      'index', v_i,
      'id', v_row.id,
      'difficulty', v_row.difficulty,
      'questionType', v_row.question_type,
      'question', v_row.question_text,
      'options', v_row.options
    );
    v_i := v_i + 1;
  end loop;

  if v_i <> array_length(v_ids, 1) then
    return null;
  end if;
  return v_out;
end;
$function$
