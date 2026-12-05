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
