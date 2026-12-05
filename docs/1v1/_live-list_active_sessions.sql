CREATE OR REPLACE FUNCTION public.list_active_sessions(p_user_id uuid)
 RETURNS TABLE(id bigint, device_identifier text, is_active boolean, last_seen timestamp with time zone, created_at timestamp with time zone, session_display text, current boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  return query
  select
    s.id,
    coalesce(s.device_identifier, ''),
    s.is_active,
    s.last_seen,
    s.created_at,
    left(coalesce(s.device_identifier, s.session_id), 12),
    false
  from public.user_sessions s
  where s.user_id = p_user_id
    and s.is_active = true
  order by s.last_seen desc;
end;
$function$
