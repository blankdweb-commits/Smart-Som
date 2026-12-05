CREATE OR REPLACE FUNCTION public.arena_answer(p_match_id uuid, p_question_index integer, p_selected text DEFAULT NULL::text, p_double boolean DEFAULT false, p_skipped boolean DEFAULT false)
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
  v_is_correct boolean := false;
  v_mult int := 1;
  v_points int := 0;
  v_skip boolean := coalesce(p_skipped, false) or p_selected is null;
  v_first boolean := false;
  v_inserted boolean;
  v_bot_turn jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_ACTIVE',
                              'status', v_m.status);
  end if;
  if v_m.starts_at is null or now() > v_m.ends_at then
    return jsonb_build_object('ok', false, 'error', 'MATCH_EXPIRED');
  end if;
  if p_question_index < 0 or p_question_index >= v_m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  if not v_skip then
    v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);
    select q.correct_answer into v_correct
    from public.questions q
    where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
    if v_correct is null then
      return jsonb_build_object('ok', false, 'error', 'NO_ANSWER_KEY');
    end if;
    v_is_correct := public._cm_normalize_answer(p_selected)
                    = public._cm_normalize_answer(v_correct);

    -- The ONE Double: consumed only by a real, non-skipped submit, and only
    -- for this question. A losing race falls through to the stored grade.
    if p_double and not exists (
      select 1 from public.competitive_match_answers
      where match_id = p_match_id and player_id = v_user and multiplier = 2
    ) then
      v_mult := 2;
    end if;

    -- Locked scoring: correct 1 (2 with Double), incorrect 0, skip 0.
    v_points := case when v_is_correct then v_mult else 0 end;
  end if;

  -- FIRST-ANSWER-WINS. The Double is spent only if this insert actually won;
  -- a replay never burns it.
  --
  -- `on conflict do nothing` does NOT raise, so the winning insert is detected
  -- via RETURNING (no row => no insert => replay). A collision on the partial
  -- uq_cma_one_double index is a DIFFERENT constraint, so it raises and is
  -- caught: the race loser falls through to the stored grade.
  begin
    insert into public.competitive_match_answers
      (match_id, player_id, question_index, selected_answer, is_correct,
       multiplier, points, skipped, is_bot)
    values
      (p_match_id, v_user, p_question_index,
       case when v_skip then null else p_selected end,
       v_is_correct, v_mult, v_points, v_skip, false)
    on conflict (match_id, player_id, question_index) do nothing
    returning true into v_inserted;
    v_first := coalesce(v_inserted, false);
  exception when unique_violation then
    v_first := false;
  end;

  if not v_first then
    select a.is_correct, a.multiplier, a.points, a.skipped
      into v_is_correct, v_mult, v_points, v_skip
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
      and a.question_index = p_question_index;
  end if;

  -- The bot answers the same index now, so the scoreboard advances live.
  v_bot_turn := public._arena_bot_turn(p_match_id, p_question_index);

  perform public._arena_log(p_match_id, v_user, 'answered',
    jsonb_build_object('index', p_question_index, 'points', v_points,
                       'multiplier', v_mult, 'skipped', v_skip));

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'questionIndex', p_question_index,
    'isCorrect', v_is_correct, 'skipped', v_skip,
    'multiplier', v_mult, 'points', v_points,
    'double', (v_mult = 2), 'replay', not v_first,
    'myScore', public._arena_score(p_match_id, v_user),
    'botTurn', v_bot_turn,
    'remainingMs', (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint);
end;
$function$
