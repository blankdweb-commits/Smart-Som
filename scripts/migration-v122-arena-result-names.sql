-- migration-v122-arena-result-names.sql
-- Fix: _arena_resolve stored the OPPONENT's name on every breakdown row.
--
-- In its settlement loop the function sets v_name to the OTHER player's name
-- (it feeds the duels history row), then wrote 'name', v_name into the
-- breakdown row of player v_p. Every row was therefore labelled with the
-- opponent, which swapped the winner and loser on the 1v1 result page
-- (a win read "You beat <your own name>", the WINNER badge sat on the loser).
--
-- This re-creates the LIVE definition with ONE line changed:
--   -  'playerId', v_p, 'name', v_name, 'result', v_oc,
--   +  'playerId', v_p, 'name', public._arena_name(v_m, v_p), 'result', v_oc,
--
-- No DML, no backfill, no signature change (no PGRST203 risk). Past rows keep
-- their stored names; the client resolves names by role, so old matches render
-- correctly too. Rollback: put the '-' line back and re-run.

BEGIN;

CREATE OR REPLACE FUNCTION public._arena_resolve(p_match_id uuid, p_reason text, p_leaver uuid DEFAULT NULL::uuid, p_actor uuid DEFAULT NULL::uuid, p_force boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_match_key text;
  v_players uuid[];
  v_p uuid;
  v_bot_id uuid;
  v_s1 jsonb;
  v_s2 jsonb;
  v_score jsonb;
  v_res jsonb;
  v_req uuid;
  v_release int;
  v_oc text;
  v_delta int;
  v_settled boolean;
  v_bal jsonb;
  v_breakdown jsonb := '[]'::jsonb;
  v_winner uuid := null;
  v_draw boolean := false;
  v_name text;
  v_opp_id uuid;
  v_status text;
  v_reason text;
  v_settled_count int := 0;
  v_stake int;
begin
  -- Re-read under a per-match advisory lock.
  v_match_key := 'arena_match:' || p_match_id::text;
  perform pg_advisory_xact_lock(hashtext(v_match_key));

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  v_stake := coalesce(v_m.stake, 0);

  -- Terminal replay: the stored verdict wins, nothing moves twice.
  if v_m.status in ('completed', 'abandoned') then
    return jsonb_build_object(
      'ok', true, 'replay', true, 'matchId', p_match_id,
      'status', v_m.status, 'outcome', v_m.outcome,
      'breakdown', coalesce(v_m.outcome -> 'breakdown', '[]'::jsonb),
      'draw', coalesce((v_m.outcome ->> 'draw')::boolean, false),
      'winnerId', v_m.outcome -> 'winnerId',
      'reason', coalesce(v_m.abandon_reason, v_m.outcome ->> 'reason'),
      'youWon', (v_m.winner_id is not null and v_m.winner_id = v_user),
      'myDelta', coalesce(v_m.outcome -> 'deltas' ->> v_user::text, '0')::int,
      'myOutcome', coalesce(v_m.outcome -> 'outcomes' ->> v_user::text, 'draw'),
      'balance', (select smart_coins from public.profiles where id = v_user));
  end if;

  if p_reason = 'time' and not p_force then
    if v_m.starts_at is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED');
    end if;
    if now() < v_m.ends_at then
      return jsonb_build_object(
        'ok', false, 'error', 'BLITZ_NOT_ENDED', 'matchId', p_match_id,
        'endsAt', v_m.ends_at,
        'remainingMs', (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint);
    end if;
  end if;
  if p_reason in ('cancel', 'no_show') and v_m.starts_at is not null
     and not p_force then
    return jsonb_build_object('ok', false, 'error', 'MATCH_ALREADY_STARTED');
  end if;
  if p_reason in ('forfeit', 'grace_expired')
     and v_m.status not in ('ready', 'active') then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FORFEITABLE',
                              'status', v_m.status);
  end if;

  v_players := public._arena_players(v_m);
  v_bot_id := case when v_m.opponent_bot is not null
                   then public._arena_bot_id(v_m.opponent_bot) else null end;

  -- 4.1 Scorecards. Identical query for humans and bots.
  if v_m.opponent_bot is not null then
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_bot_id);
  else
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_players[2]);
  end if;

  -- 4.2 Verdict (unchanged: points DESC, correct DESC, else DRAW).
  if p_reason = 'time' then
    if (v_s1 ->> 'points')::int > (v_s2 ->> 'points')::int then
      v_winner := v_players[1];
    elsif (v_s1 ->> 'points')::int < (v_s2 ->> 'points')::int then
      if v_m.opponent_bot is not null then
        v_winner := null; v_draw := false;
      else
        v_winner := v_players[2];
      end if;
    elsif (v_s1 ->> 'correct')::int > (v_s2 ->> 'correct')::int then
      v_winner := v_players[1];
    elsif (v_s1 ->> 'correct')::int < (v_s2 ->> 'correct')::int then
      if v_m.opponent_bot is not null then
        v_winner := null; v_draw := false;
      else
        v_winner := v_players[2];
      end if;
    else
      v_draw := true;
    end if;
    v_status := 'completed';
    v_reason := 'time';
  elsif p_reason in ('forfeit', 'grace_expired') then
    v_status := 'abandoned';
    v_reason := p_reason;
  else
    v_status := 'abandoned';
    v_reason := p_reason;
    v_draw := true;
  end if;

  -- 4.3 Release the escrow.
  foreach v_p in array v_players loop
    v_score := public._arena_score(p_match_id, v_p);
    v_release := 0;
    v_oc := 'draw';

    if p_reason = 'time' then
      if v_draw then
        v_release := v_stake; v_oc := 'draw';
      elsif v_winner = v_p then
        v_release := v_stake * 2; v_oc := 'win';
      else
        v_release := 0; v_oc := 'loss';
      end if;
    elsif p_reason in ('forfeit', 'grace_expired') then
      if v_p = p_leaver then
        v_release := 0; v_oc := 'loss';
      else
        v_release := v_stake; v_oc := 'draw';   -- refunded
      end if;
    else
      v_release := v_stake; v_oc := 'draw';     -- cancelled: refund both
    end if;

    -- The stake was debited at create, so the NET movement is the release
    -- minus what was held: +stake / -stake / 0.
    v_delta := v_release - v_stake;

    v_settled := true;
    v_bal := to_jsonb(coalesce(
      (select p2.smart_coins from public.profiles p2 where p2.id = v_p), 0));

    if v_stake > 0 and v_release <> 0 then
      v_res := public._arena_release(
        p_match_id, v_p, v_release,
        case when v_release > v_stake then 'arena_win'
             when p_reason in ('forfeit', 'grace_expired') then 'arena_forfeit_refund'
             else 'arena_refund' end,
        case when p_reason = 'time' and v_oc = 'win' then 'earn' else 'refund' end,
        jsonb_build_object('stake', v_stake, 'reason', p_reason,
                           'outcome', v_oc, 'points', v_score -> 'points'));
      v_settled := coalesce((v_res ->> 'ok')::boolean, false);
      if v_settled then
        -- The release moved the balance, so re-read it rather than trusting the
        -- pre-release value.
        v_bal := to_jsonb(coalesce(
          (v_res ->> 'balanceAfter')::int,
          (select p2.smart_coins from public.profiles p2 where p2.id = v_p), 0));
      end if;
      if v_settled then v_settled_count := v_settled_count + 1; end if;
    end if;

    -- Opponent identity for the history row.
    if v_p = v_m.creator_id then
      v_opp_id := v_m.opponent_id;
      v_name := public._arena_name(v_m, v_m.opponent_id);
    else
      v_opp_id := v_m.creator_id;
      v_name := public._arena_name(v_m, v_m.creator_id);
    end if;

    -- A free practice match is not a duel: no history row, no stats, no coins.
    if v_stake > 0 then
      v_req := md5('arena:history:' || p_match_id::text || ':' || v_p::text)::uuid;
      insert into public.duels
        (user_id, opponent, opponent_id, mode, stake, outcome, delta,
         transaction_type, client_request_id)
      values
        (v_p, v_name, v_opp_id, v_m.match_type, v_stake, v_oc, v_delta,
         case when v_oc = 'win' then 'duel_win'
              when v_oc = 'loss' then 'duel_loss'
              else 'duel_draw' end, v_req);
    end if;

    -- Verified competitive stats ONLY for a fully-played, WAGERED HUMAN duel.
    if v_stake > 0
       and v_m.opponent_id is not null
       and coalesce((v_score ->> 'answers')::int, 0) > 0
       and p_reason = 'time'
       and (v_s1 ->> 'answers')::int > 0
       and (v_s2 ->> 'answers')::int > 0 then
      insert into public.competitive_stats
        (user_id, competitive_matches, competitive_wins,
         one_v_one_matches, one_v_one_wins,
         three_v_three_matches, three_v_three_wins,
         last_match_at, updated_at)
      values
        (v_p, 1, case when v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'duel' then 1 else 0 end,
         case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'triple' then 1 else 0 end,
         case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end,
         now(), now())
      on conflict (user_id) do update set
        competitive_matches   = public.competitive_stats.competitive_matches + 1,
        competitive_wins      = public.competitive_stats.competitive_wins
                                  + (case when v_oc = 'win' then 1 else 0 end),
        one_v_one_matches     = public.competitive_stats.one_v_one_matches
                                  + (case when v_m.match_type = 'duel' then 1 else 0 end),
        one_v_one_wins        = public.competitive_stats.one_v_one_wins
                                  + (case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end),
        three_v_three_matches = public.competitive_stats.three_v_three_matches
                                  + (case when v_m.match_type = 'triple' then 1 else 0 end),
        three_v_three_wins    = public.competitive_stats.three_v_three_wins
                                  + (case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end),
        last_match_at = now(),
        updated_at = now();
    end if;

    perform public.refresh_duel_risk(v_p);

    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', v_p, 'name', public._arena_name(v_m, v_p), 'result', v_oc,
      'delta', v_delta, 'stake', v_stake,
      'settled', v_settled, 'balance', v_bal,
      'points', v_score -> 'points', 'correct', v_score -> 'correct',
      'incorrect', v_score -> 'incorrect', 'skipped', v_score -> 'skipped',
      'answers', v_score -> 'answers');
  end loop;

  -- The leaver's held stake is consumed: route it to the treasury when one is
  -- configured so total supply is conserved.
  if p_reason in ('forfeit', 'grace_expired') and p_leaver is not null then
    perform public._arena_treasury(p_match_id, v_stake, 'arena_forfeit_pool');
  end if;

  -- Bot scorecard appended so the client renders ONE identical scorecard for
  -- humans and bots alike.
  if v_bot_id is not null then
    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', null,
      'name', public._arena_name(v_m, null),
      'isBot', true,
      'result', case when v_winner is null and not v_draw then 'win' else 'loss' end,
      'delta', 0, 'stake', 0,
      'settled', true,
      'points', v_s2 -> 'points', 'correct', v_s2 -> 'correct',
      'incorrect', v_s2 -> 'incorrect', 'skipped', v_s2 -> 'skipped',
      'answers', v_s2 -> 'answers');
  end if;

  update public.competitive_matches
     set status = v_status,
         completed_at = now(),
         winner_id = v_winner,
         wager_released = true,
         abandoned_by = case when p_reason in ('forfeit', 'grace_expired')
                             then p_leaver else null end,
         abandon_reason = case when v_status = 'abandoned' then p_reason else null end,
         outcome = jsonb_build_object(
           'status', v_status, 'reason', p_reason, 'format', 'blitz',
           'winnerId', v_winner, 'draw', v_draw,
           'stake', v_stake,
           'breakdown', v_breakdown,
           'deltas', (
             select jsonb_object_agg(b ->> 'playerId', b ->> 'delta')
             from jsonb_array_elements(v_breakdown) b
             where (b ->> 'playerId') is not null),
           'outcomes', (
             select jsonb_object_agg(b ->> 'playerId', b ->> 'result')
             from jsonb_array_elements(v_breakdown) b
             where (b ->> 'playerId') is not null))
   where id = p_match_id
     and status in ('waiting', 'ready', 'active');

  perform public._arena_log(p_match_id, p_actor, 'settled',
    jsonb_build_object('reason', p_reason, 'leaver', p_leaver,
                       'draw', v_draw, 'winner', v_winner,
                       'stake', v_stake,
                       'players_settled', v_settled_count));

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'status', v_status, 'reason', p_reason,
    'draw', v_draw, 'winnerId', v_winner, 'stake', v_stake,
    'youWon', (v_winner = v_user and v_user is not null),
    'myDelta', coalesce(
      (select (b ->> 'delta')::int from jsonb_array_elements(v_breakdown) b
        where b ->> 'playerId' = v_user::text), 0),
    'myOutcome', coalesce(
      (select b ->> 'result' from jsonb_array_elements(v_breakdown) b
        where b ->> 'playerId' = v_user::text), 'draw'),
    'balance', (select smart_coins from public.profiles where id = v_user),
    'breakdown', v_breakdown);
end;
$function$
;

REVOKE ALL ON FUNCTION public._arena_resolve(uuid, text, uuid, uuid, boolean) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public._arena_resolve(uuid, text, uuid, uuid, boolean) TO service_role;

COMMIT;
