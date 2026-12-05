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
