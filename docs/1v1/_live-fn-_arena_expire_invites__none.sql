CREATE OR REPLACE FUNCTION public._arena_expire_invites()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_window int;
  v_n int;
begin
  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window);
  get diagnostics v_n = row_count;
  return v_n;
end;
$function$
