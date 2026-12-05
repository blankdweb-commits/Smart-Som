### _arena_board(p_count integer)
CREATE OR REPLACE FUNCTION public._arena_board(p_count integer DEFAULT 40)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_ids text[];
begin
  v_ids := array(
    select z.id
    from (
      select c.id,
             c.diff_rank,
             (floor(random() * 1000000000))::int as sub_key,
             (floor(random() * 1000000000))::int as within_subject,
             row_number() over (partition by c.diff_rank order by c.id) as rn_by_diff
      from (
        select q.id,
               case lower(coalesce(q.difficulty, ''))
                 when 'easy' then 0
                 when 'moderate' then 1
                 when 'hard' then 2
                 when 'expert' then 3
                 else 0
               end as diff_rank
        from public.questions q
        where q.exam_framework = 'NMCN'
          and q.is_active
          and q.question_text is not null
          and q.correct_answer is not null
          and q.options is not null
          and jsonb_typeof(q.options) = 'array'
          and jsonb_array_length(q.options) >= 2
      ) c
    ) z
    left join (
      select t.fill_rank, t.want from (values (0, 8), (1, 12), (2, 12), (3, 8)) as t(fill_rank, want)
    ) t on t.fill_rank = z.diff_rank
    order by
      (case when z.rn_by_diff <= coalesce(t.want, 0) then 0 else 1 end),
      z.sub_key,
      z.within_subject
    limit p_count
  );

  if v_ids is null or array_length(v_ids, 1) < 4 then
    return null;
  end if;

  return (
    select coalesce(jsonb_agg(x.id::text order by x.ord), '[]'::jsonb)
    from unnest(v_ids) with ordinality as x(id, ord)
  );
end;
$function$

===END===
### _arena_create_match_core(p_mode text, p_stake integer, p_opponent_id uuid, p_bot text, p_practice boolean)
CREATE OR REPLACE FUNCTION public._arena_create_match_core(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid, p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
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
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  v_rules := public._arena_rules();
  v_count := coalesce((v_rules ->> 'question_count')::int, 40);
  v_dur := coalesce((v_rules ->> 'duration_seconds')::int, 90);

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;

  -- Practice is tutor-only and always free: the stake is forced to 0 server-side
  -- so a client can never buy a coinless duel against a human.
  if v_practice then
    if v_bot is null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_NEEDS_BOT');
    end if;
    if v_opp is not null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_IS_SOLO');
    end if;
    v_stake := 0;
  elsif v_bot is null and v_opp is null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_REQUIRED');
  elsif not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = v_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  -- v107: activation is no longer required. A staked duel needs 5 SC; practice
  -- (stake forced to 0 above) does not.
  v_min := greatest(v_stake, 5);
  if not v_practice and coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if v_bot is not null and v_bot not in ('house', 'apollo', 'zainab') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_BOT');
  elsif v_bot is not null then
    v_opp := null;
  elsif v_opp = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  perform public._arena_touch_presence(v_user);

  -- Concurrency: advisory lock on BOTH players in sorted order.
  v_locks := array(
    select distinct unnest(
      array[v_user::text, coalesce(v_opp::text, v_user::text)]) order by 1);
  foreach v_lock in array v_locks loop
    perform pg_advisory_xact_lock(hashtext('arena_user:' || v_lock));
  end loop;

  if v_opp is not null then
    select * into v_opp_prof from public.profiles where id = v_opp;
    if v_opp_prof.id is null then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND');
    end if;
    if coalesce(v_opp_prof.smart_coins, 0) < v_min then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC',
                                'minCoins', v_min);
    end if;
  end if;

  -- Replay for a racing pair: both callers get the SAME match id + SAME board.
  select cm.id into v_existing
  from public.competitive_matches cm
  where cm.format = 'blitz'
    and cm.status in ('waiting', 'ready', 'active')
    and cm.stake = v_stake
    and cm.opponent_bot is not distinct from v_bot
    and cm.created_at > now() - interval '10 minutes'
    and ((cm.creator_id = v_user and cm.opponent_id is not distinct from v_opp)
      or (v_opp is not null and cm.creator_id = v_opp and cm.opponent_id = v_user))
  order by cm.created_at desc
  limit 1;

  if v_existing is not null then
    v_questions := public._cm_serve_questions(
      (select cm.question_ids from public.competitive_matches cm where cm.id = v_existing));
    if v_questions is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
    end if;
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', v_existing,
                              'status', (select cm.status from public.competitive_matches cm where cm.id = v_existing),
                              'format', 'blitz', 'stake', v_stake,
                              'practice', v_practice,
                              'opponentBot', v_bot, 'questionCount', v_count,
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                              'questions', v_questions);
  end if;

  -- ONE active match per player (safe now: both players are locked above).
  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;
  if v_opp is not null and public._arena_in_active_match(v_opp) is not null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY',
                              'matchId', public._arena_in_active_match(v_opp));
  end if;

  v_qids := public._arena_board(v_count);
  if v_qids is null then
    return jsonb_build_object('ok', false, 'error', 'NO_QUESTIONS');
  end if;
  v_questions := public._cm_serve_questions(v_qids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_m := gen_random_uuid();
  v_status := case when v_bot is not null then 'ready' else 'waiting' end;

  begin
    insert into public.competitive_matches
      (id, match_type, stake, status, framework, format,
       creator_id, opponent_id, opponent_bot, question_ids, question_count,
       creator_ready, opponent_ready, ready_at, duration_seconds,
       wager_creator_held, wager_opponent_held, escrow_amount,
       last_seen_creator_at, last_seen_opponent_at)
    values
      (v_m, 'duel', v_stake, v_status, 'NMCN', 'blitz',
       v_user, v_opp, v_bot, v_qids, jsonb_array_length(v_qids),
       true, (v_bot is not null), (case when v_bot is not null then now() else null end),
       v_dur,
       (v_stake = 0), (v_stake > 0 and v_opp is not null), 0,
       now(), (case when v_opp is not null then now() else null end));

    -- Practice moves no coins: there is nothing to escrow.
    if v_stake > 0 then
      v_res := public._arena_hold(v_m, v_user, v_stake);
      if not coalesce((v_res ->> 'ok')::boolean, false) then
        raise exception 'ESCROW_CREATOR_FAILED' using errcode = 'P0001';
      end if;

      if v_opp is not null then
        v_res := public._arena_hold(v_m, v_opp, v_stake);
        if not coalesce((v_res ->> 'ok')::boolean, false) then
          raise exception 'ESCROW_OPPONENT_FAILED' using errcode = 'P0001';
        end if;
      end if;
    end if;

    update public.competitive_matches
       set wager_creator_held = (v_stake > 0),
           wager_opponent_held = (v_stake > 0 and v_opp is not null),
           escrow_amount = v_stake * (case when v_opp is not null then 2 else 1 end)
     where id = v_m;
  exception when others then
    return jsonb_build_object(
      'ok', false, 'error', 'ESCROW_FAILED',
      'detail', case when sqlerrm like '%ESCROW_OPPONENT%' then 'OPPONENT_INSUFFICIENT_SC'
                     else 'INSUFFICIENT_SC' end,
      'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end;

  perform public._arena_log(v_m, v_user, 'created', jsonb_build_object(
    'stake', v_stake, 'bot', v_bot, 'opponent', v_opp, 'practice', v_practice,
    'escrow', v_stake * (case when v_opp is not null then 2 else 1 end)));

  delete from public.arena_queue where user_id in (v_user, v_opp);

  return jsonb_build_object('ok', true, 'replay', false, 'matchId', v_m,
                            'status', v_status, 'format', 'blitz',
                            'stake', v_stake, 'practice', v_practice,
                            'opponentBot', v_bot,
                            'durationSeconds', v_dur,
                            'escrowed', v_stake * (case when v_opp is not null then 2 else 1 end),
                            'questionCount', jsonb_array_length(v_qids),
                            'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                            'questions', v_questions);
end;
$function$

===END===
### arena_answer(p_match_id uuid, p_question_index integer, p_selected text, p_double boolean, p_skipped boolean)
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

===END===
### arena_create_match(p_mode text, p_stake integer, p_opponent_id uuid, p_bot text, p_practice boolean)
CREATE OR REPLACE FUNCTION public.arena_create_match(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid, p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_core jsonb;
  v_bot text := p_bot;
  v_stake integer := coalesce(p_stake, 0);
  v_practice boolean := coalesce(p_practice, false);
begin
  -- THE COIN-BURN FIX. A tutor bot is never a real opponent, so a bot match is
  -- ALWAYS practice: stake forced to 0, no escrow, no history row, no verified
  -- stats — regardless of what the client asked for. p_practice=true in the
  -- core already rejects a bot-less call (PRACTICE_NEEDS_BOT) and a bot-plus-
  -- opponent call (PRACTICE_IS_SOLO), which are both nonsense anyway.
  if v_bot is not null then
    v_practice := true;
    v_stake := 0;
  end if;

  v_core := public._arena_create_match_core(p_mode, v_stake, p_opponent_id, v_bot, v_practice);

  -- Record the pre-decided outcome once, at creation, so _arena_bot_turn can
  -- play it out for the whole match and the decision is auditable.
  if coalesce((v_core ->> 'ok')::boolean, false)
     and (v_core ->> 'matchId') is not null
     and v_bot is not null then
    update public.competitive_matches
       set bot_will_win = (random()::numeric < public._arena_bot_win_rate(v_bot))
     where id = (v_core ->> 'matchId')::uuid
       and bot_will_win is null;
  end if;

  return v_core;
end;
$function$

===END===
### arena_enqueue(p_mode text, p_stake integer, p_format text)
CREATE OR REPLACE FUNCTION public.arena_enqueue(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_format text DEFAULT 'blitz'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_prof public.profiles%rowtype;
  v_lock text;
  v_partner record;
  v_res jsonb;
  v_min int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  v_rules := public._arena_rules();
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;
  if p_format <> 'blitz' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_FORMAT_LOCKED');
  end if;
  if not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = p_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  v_min := greatest(p_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;

  v_lock := 'arena_queue:' || p_mode || ':' || p_stake::text;
  perform pg_advisory_xact_lock(hashtext(v_lock));

  select q.user_id into v_partner
  from public.arena_queue q
  join public.profiles p on p.id = q.user_id
  where q.user_id <> v_user
    and q.mode = p_mode
    and q.stake = p_stake
    and q.format = 'blitz'
    and coalesce(p.smart_coins, 0) >= v_min
    and public._arena_in_active_match(q.user_id) is null
  order by q.created_at asc
  limit 1;

  if v_partner is null then
    insert into public.arena_queue (user_id, mode, stake, format)
    values (v_user, p_mode, p_stake, 'blitz')
    on conflict (user_id) do update
      set created_at = now(), mode = excluded.mode,
          stake = excluded.stake, format = excluded.format;
    return jsonb_build_object('ok', true, 'queued', true, 'stake', p_stake,
                              'minCoins', v_min,
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  delete from public.arena_queue where user_id in (v_user, v_partner.user_id);

  v_res := public.arena_create_match('duel', p_stake, v_partner.user_id, null, false);
  if not coalesce((v_res ->> 'ok')::boolean, false) then
    insert into public.arena_queue (user_id, mode, stake, format)
    values (v_partner.user_id, p_mode, p_stake, 'blitz')
    on conflict (user_id) do nothing;
    return v_res;
  end if;

  perform public._arena_log((v_res ->> 'matchId')::uuid, v_user, 'queued_match'::text,
    jsonb_build_object('partner', v_partner.user_id, 'stake', p_stake));

  return v_res;
end;
$function$

===END===
### arena_invite(p_to_user uuid, p_stake integer)
CREATE OR REPLACE FUNCTION public.arena_invite(p_to_user uuid, p_stake integer DEFAULT 2)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_prof public.profiles%rowtype;
  v_target public.profiles%rowtype;
  v_stake int := coalesce(p_stake, 2);
  v_min int;
  v_id bigint;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_to_user is null or p_to_user = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  perform public._arena_sweep();

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  v_rules := public._arena_rules();
  if not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
     where t::int = v_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  v_min := greatest(v_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH');
  end if;

  select * into v_target from public.profiles where id = p_to_user;
  if v_target.id is null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND');
  end if;

  -- Target-side refusals. busy -> blocked -> open pair -> coins.
  if public._arena_in_active_match(p_to_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY');
  end if;
  if public._blocked_between(v_user, p_to_user) then
    return jsonb_build_object('ok', false, 'error', 'BLOCKED');
  end if;
  if exists (select 1 from public.arena_invites i
              where i.status = 'pending'
                and ((i.from_user = v_user and i.to_user = p_to_user)
                  or (i.from_user = p_to_user and i.to_user = v_user))) then
    return jsonb_build_object('ok', false, 'error', 'INVITE_ALREADY_OPEN');
  end if;
  if coalesce(v_target.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC',
                              'balance', coalesce(v_target.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  insert into public.arena_invites (from_user, to_user, stake)
  values (v_user, p_to_user, v_stake)
  on conflict do nothing
  returning id into v_id;

  if v_id is null then
    if exists (select 1 from public.arena_invites i
                where i.status = 'pending'
                  and ((i.from_user = v_user and i.to_user = p_to_user)
                    or (i.from_user = p_to_user and i.to_user = v_user))) then
      return jsonb_build_object('ok', false, 'error', 'INVITE_ALREADY_OPEN');
    end if;
    return jsonb_build_object('ok', false, 'error', 'ALREADY_RELATED');
  end if;

  return jsonb_build_object('ok', true, 'inviteId', v_id, 'stake', v_stake,
                            'minCoins', v_min,
                            'toName', public._person_name(p_to_user, 'pseudonym'),
                            'toUserId', p_to_user);
end;
$function$

===END===
### arena_invite_respond(p_invite_id bigint, p_accept boolean)
CREATE OR REPLACE FUNCTION public.arena_invite_respond(p_invite_id bigint, p_accept boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
  v_window int;
  v_res jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id for update;
  if v_inv.id is null or v_inv.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  -- NULL-safe on purpose: `to_user <> auth.uid()` alone would be NULL (and so
  -- skipped) for an unauthenticated caller. v78 fixed exactly that bug in
  -- respond_relationship (v77), so the same trap is closed here from the start.
  if v_inv.to_user is null or v_inv.to_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  if v_inv.created_at < now() - make_interval(secs => v_window) then
    update public.arena_invites
       set status = 'expired', responded_at = now()
     where id = p_invite_id;
    return jsonb_build_object('ok', false, 'error', 'INVITE_EXPIRED');
  end if;

  if not p_accept then
    update public.arena_invites
       set status = 'declined', responded_at = now()
     where id = p_invite_id;
    return jsonb_build_object('ok', true, 'declined', true);
  end if;

  -- Accept: build the match through the ONE canonical path, so escrow, the
  -- board, the seal and settlement are byte-identical to a direct challenge.
  -- The accepter becomes creator_id and both sides are escrowed by the same
  -- logic that has been proven by e2e-arena.
  v_res := public.arena_create_match(
    p_mode        => 'duel',
    p_stake       => v_inv.stake,
    p_opponent_id => v_inv.from_user);

  if coalesce((v_res ->> 'ok')::boolean, false) is not true then
    -- Leave the invite pending so they can retry, EXCEPT when the reason makes
    -- retry pointless (they can never afford it / not activated).
    if v_res ->> 'error' in ('OPPONENT_INSUFFICIENT_SC', 'OPPONENT_NOT_ACTIVATED',
                             'OPPONENT_NOT_FOUND', 'INVALID_STAKE') then
      update public.arena_invites
         set status = 'declined', responded_at = now()
       where id = p_invite_id;
      return jsonb_build_object('ok', false, 'error', v_res ->> 'error',
                                'balance', coalesce((select smart_coins
                                                       from public.profiles
                                                      where id = v_user), 0));
    end if;
    return jsonb_build_object('ok', false, 'error', coalesce(v_res ->> 'error', 'INVITE_FAILED'),
                              'detail', v_res);
  end if;

  update public.arena_invites
     set status = 'accepted', responded_at = now(), match_id = (v_res ->> 'matchId')::uuid
   where id = p_invite_id;

  -- The result is the create result plus the invite id, so the client can adopt
  -- the match without a second round trip.
  return v_res || jsonb_build_object('ok', true, 'inviteId', p_invite_id);
end;
$function$

===END===
### arena_state(p_match_id uuid)
CREATE OR REPLACE FUNCTION public.arena_state(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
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
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  v_rules := public._arena_rules();
  v_questions := public._cm_serve_questions(v_m.question_ids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_bot_id := case when v_m.opponent_bot is not null
                   then public._arena_bot_id(v_m.opponent_bot) else null end;
  v_opp_live := case when v_m.creator_id = v_user then v_m.opponent_id
                     else v_m.creator_id end;

  v_my_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
  );

  v_opp_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id
      and a.player_id = coalesce(v_opp_live, v_bot_id)
  );

  v_opp_score := public._arena_score(p_match_id, coalesce(v_opp_live, v_bot_id));

  v_remaining := case when v_m.starts_at is null then null
    else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end;

  -- Flow: the caller's own rhythm only. Elapsed uses extract(epoch), never a
  -- raw interval cast (v101 42846).
  v_flow := public._arena_flow_state(v_m.flow_events, v_user);
  if v_m.starts_at is not null and v_m.ends_at is not null then
    v_elapsed_ms := greatest(
      0,
      least(
        ((extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint,
        greatest(0, (extract(epoch from (v_m.ends_at - v_m.starts_at)) * 1000)::bigint)
      )
    );
  end if;
  v_flow_on := public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed_ms);

  v_review := public._arena_review(p_match_id, v_user);

  return jsonb_build_object(
    'ok', true, 'matchId', v_m.id, 'status', v_m.status,
    'mode', v_m.match_type, 'format', 'blitz',
    'stake', coalesce(v_m.stake, 0),
    'practice', (coalesce(v_m.stake, 0) = 0),
    'framework', 'NMCN', 'questionCount', v_m.question_count,
    'opponentBot', v_m.opponent_bot,
    'opponentName', public._arena_name(v_m, v_opp_live),
    'opponentIsBot', (v_m.opponent_bot is not null),
    'escrowed', coalesce(v_m.escrow_amount, 0),
    'balance', (select smart_coins from public.profiles where id = v_user),
    'creatorReady', v_m.creator_ready, 'opponentReady', v_m.opponent_ready,
    'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at,
    'remainingMs', v_remaining,
    'graceSeconds', coalesce((v_rules ->> 'grace_seconds')::int, 15),
    'opponentDisconnected', (v_m.opponent_id is not null
      and v_m.disconnected_opponent_at is not null),
    'canCancel', (v_m.creator_id = v_user and v_m.starts_at is null),
    'canForfeit', (v_m.status in ('ready', 'active')),
    'myScore', public._arena_score(p_match_id, v_user),
    'opponentScore', v_opp_score,
    'flowActive', coalesce((v_flow->>'active')::boolean, false),
    'pace', coalesce((v_flow->>'pace')::integer, 6),
    'flowOnMs', coalesce(v_flow_on, 0),
    'myAnswers', v_my_answers,
    'opponentAnswers', v_opp_answers,
    'questions', v_questions,
    'review', v_review,
    'outcome', v_m.outcome,
    'abandonReason', v_m.abandon_reason);
end;
$function$

===END===
