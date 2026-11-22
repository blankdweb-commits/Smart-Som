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
