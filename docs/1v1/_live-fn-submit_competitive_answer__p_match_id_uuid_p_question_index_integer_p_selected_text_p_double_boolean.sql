CREATE OR REPLACE FUNCTION public.submit_competitive_answer(p_match_id uuid, p_question_index integer DEFAULT 0, p_selected text DEFAULT NULL::text, p_double boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_qid text;
  v_correct text;
  v_is_correct boolean;
  v_first boolean := false;
  v_existing_id record;
  v_expires timestamptz;
  v_mult int := 1;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_ACTIVE', 'status', v_m.status);
  end if;

  -- Answer window per format: sudden-death = 30s/question from battle start
  -- (unchanged); blitz = the shared 90s wall-clock.
  if v_m.format = 'blitz' then
    if v_m.starts_at is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED');
    end if;
    v_expires := v_m.ends_at;
  else
    v_expires := v_m.started_at + (v_m.question_count * interval '30 seconds');
  end if;
  if now() > v_expires then
    return jsonb_build_object('ok', false, 'error', 'MATCH_EXPIRED');
  end if;

  if p_question_index < 0 or p_question_index >= v_m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);

  -- Grade against the stored answer key; the question must still verify NMCN.
  select q.correct_answer into v_correct
  from public.questions q
  where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
  if v_correct is null then
    return jsonb_build_object('ok', false, 'error', 'NO_ANSWER_KEY');
  end if;

  -- The request carries NO `correct` field; correctness is always derived here.
  v_is_correct := public._cm_normalize_answer(p_selected) = public._cm_normalize_answer(v_correct);

  -- One-time "???" Double (blitz): the x2 multiplier is granted to at most one
  -- answer per player per match. The partial unique index uq_cma_one_double
  -- enforces it even under a simultaneous double-flag; a losing race simply
  -- falls through to the stored grade (no double).
  if v_m.format = 'blitz' and p_double then
    if not exists (
      select 1 from public.competitive_match_answers
      where match_id = p_match_id and player_id = v_user and multiplier = 2
    ) then
      v_mult := 2;
    end if;
  end if;

  -- FIRST-ANSWER-WINS: concurrent/double submissions collapse onto one row and a
  -- replay returns the stored (first) grade.
  begin
    insert into public.competitive_match_answers
      (match_id, player_id, question_index, selected_answer, is_correct, multiplier)
    values
      (p_match_id, v_user, p_question_index, p_selected, v_is_correct, v_mult)
    on conflict (match_id, player_id, question_index) do nothing
    returning match_id into v_existing_id;
    if v_existing_id.match_id is not null then
      v_first := true;
    else
      v_first := false;
    end if;
  exception when others then
    v_first := false;
  end;

  if not v_first then
    select is_correct, multiplier into v_is_correct, v_mult
    from public.competitive_match_answers
    where match_id = p_match_id and player_id = v_user and question_index = p_question_index;
  end if;

  return jsonb_build_object('ok', true, 'matchId', p_match_id,
                            'questionIndex', p_question_index,
                            'isCorrect', v_is_correct,
                            'multiplier', v_mult,
                            'double', (v_mult = 2),
                            'replay', not v_first);
end;
$function$
