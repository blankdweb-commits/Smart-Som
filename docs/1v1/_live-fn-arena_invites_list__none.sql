CREATE OR REPLACE FUNCTION public.arena_invites_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_window int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  perform public._arena_touch_presence(v_user);

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);

  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window)
     and (from_user = v_user or to_user = v_user);

  return jsonb_build_object(
    'ok', true,
    'windowSeconds', v_window,
    'incoming', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', false) as obj
            from (
              select i.id, i.stake, i.created_at, i.from_user as other_user
                from public.arena_invites i
               where i.to_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'outgoing', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', true) as obj
            from (
              select i.id, i.stake, i.created_at, i.to_user as other_user
                from public.arena_invites i
               where i.from_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'ready', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'matchId', i.match_id,
                   'stake', i.stake,
                   'acceptedAt', i.responded_at,
                   'userId', i.to_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, i.to_user)
                                then public._person_name(i.to_user, 'real')
                              else public._person_name(i.to_user, 'pseudonym')
                            end) as obj
            from (
              select i.id, i.match_id, i.stake, i.responded_at, i.to_user
                from public.arena_invites i
               where i.from_user = v_user
                 and i.status = 'accepted'
                 and i.match_id is not null
                 and i.joined_at is null
                 and i.responded_at > now() - interval '10 minutes'
               order by i.responded_at asc
            ) i
        ) t
    ), '[]'::jsonb)
  );
end;
$function$
