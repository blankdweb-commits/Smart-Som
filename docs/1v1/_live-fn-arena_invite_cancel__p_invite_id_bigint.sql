CREATE OR REPLACE FUNCTION public.arena_invite_cancel(p_invite_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id;
  if v_inv.id is null or v_inv.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  if v_inv.from_user is null or v_inv.from_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;

  update public.arena_invites
     set status = 'cancelled', responded_at = now()
   where id = p_invite_id;
  return jsonb_build_object('ok', true, 'cancelled', true);
end;
$function$
