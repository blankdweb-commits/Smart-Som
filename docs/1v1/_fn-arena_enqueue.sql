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
