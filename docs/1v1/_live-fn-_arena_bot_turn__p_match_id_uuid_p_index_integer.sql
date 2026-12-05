CREATE OR REPLACE FUNCTION public._arena_bot_turn(p_match_id uuid, p_index integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_m public.competitive_matches%rowtype;
  v_bot uuid;
  v_qid text;
  v_opts jsonb;
  v_correct text;
  v_wrong jsonb;
  v_is_correct boolean := false;
  v_skip boolean := false;
  v_mult int := 1;
  v_pick text;
  v_points int := 0;
  v_skill numeric;
begin
  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null or v_m.opponent_bot is null then
    return null;
  end if;
  if p_index < 0 or p_index >= v_m.question_count then
    return null;
  end if;

  v_bot := public._arena_bot_id(v_m.opponent_bot);

  if exists (
    select 1 from public.competitive_match_answers
    where match_id = p_match_id and player_id = v_bot and question_index = p_index
  ) then
    return jsonb_build_object('ok', true, 'replay', true);
  end if;

  v_qid := jsonb_array_element_text(v_m.question_ids, p_index);
  select q.options, q.correct_answer into v_opts, v_correct
  from public.questions q
  where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
  if v_opts is null or v_correct is null then
    return null;
  end if;

  -- THE ONLY CHANGE. The bot plays at 0.93 when this match was decided a win
  -- for it and 0.42 when it was decided a loss, instead of one flat skill.
  -- A null bot_will_win (a match created before v86) falls back to the old
  -- flat skill so historical rows are not rewritten retroactively.
  if v_m.bot_will_win is null then
    v_skill := public._arena_bot_skill(v_m.opponent_bot);
  else
    v_skill := coalesce(
      ((public._arena_bot_rules() -> 'accuracy')
        ->> (case when v_m.bot_will_win then 'win' else 'lose' end))::numeric,
      case when v_m.bot_will_win then 0.93 else 0.42 end);
  end if;

  -- The bot spends its ONE Double on the same deterministic mid-board question
  -- every match, so the power-up is visible and testable rather than random.
  if p_index = (v_m.question_count / 2)
     and not exists (
       select 1 from public.competitive_match_answers
       where match_id = p_match_id and player_id = v_bot and multiplier = 2
     ) then
    v_mult := 2;
  end if;

  -- Same skip semantics as a human skip: 0 points, counted as skipped.
  if random()::numeric < 0.03 then
    v_skip := true;
    v_pick := null;
    v_is_correct := false;
    v_points := 0;
  elsif random()::numeric < v_skill then
    v_is_correct := true;
    v_pick := v_correct;
    v_points := v_mult;
  else
    v_is_correct := false;
    select coalesce(jsonb_agg(e), '[]'::jsonb) into v_wrong
    from jsonb_array_elements_text(v_opts) e
    where public._cm_normalize_answer(e) <> public._cm_normalize_answer(v_correct);
    if v_wrong is null or jsonb_array_length(v_wrong) = 0 then
      v_is_correct := true;
      v_pick := v_correct;
      v_points := v_mult;
    else
      v_pick := v_wrong[(floor(random() * jsonb_array_length(v_wrong)) + 1)::int];
      v_points := 0;
    end if;
  end if;

  insert into public.competitive_match_answers
    (match_id, player_id, question_index, selected_answer, is_correct,
     multiplier, points, skipped, is_bot)
  values
    (p_match_id, v_bot, p_index, v_pick, v_is_correct,
     v_mult, v_points, v_skip, true)
    on conflict (match_id, player_id, question_index) do nothing;

  return jsonb_build_object('ok', true, 'points', v_points,
                            'correct', v_is_correct, 'skipped', v_skip);
end;
$function$
