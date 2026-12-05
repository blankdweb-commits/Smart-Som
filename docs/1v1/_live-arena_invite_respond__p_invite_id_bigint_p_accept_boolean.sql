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
