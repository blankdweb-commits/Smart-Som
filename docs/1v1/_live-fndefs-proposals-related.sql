### _has_crown(p_user uuid)
CREATE OR REPLACE FUNCTION public._has_crown(p_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.user_cosmetics uc
      join public.marketplace_products mp on mp.sku = uc.sku
     where uc.user_id = p_user
       and uc.sku = 'crown-001'
       and uc.equipped
  );
$function$

===END===
### list_active_sessions(p_user_id uuid)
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

===END===
### register_session(p_user_id uuid, p_session_id text, p_device_identifier text)
CREATE OR REPLACE FUNCTION public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  new_id bigint;
begin
  -- Revoke any prior active sessions for this user (force single-device).
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id and is_active = true;

  insert into public.user_sessions (user_id, session_id, device_identifier)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''))
  returning id into new_id;

  return new_id;
end;
$function$

===END===
### register_session(p_user_id uuid, p_session_id text, p_device_identifier text, p_grace_seconds integer)
CREATE OR REPLACE FUNCTION public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text, p_grace_seconds integer DEFAULT 600)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  new_id bigint;
begin
  -- Revoke only devices that have gone quiet for longer than the grace window.
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id
     and is_active = true
     and session_id <> p_session_id
     and last_seen < now() - make_interval(secs => p_grace_seconds);

  -- This device always registers/touches as active.
  insert into public.user_sessions (user_id, session_id, device_identifier, is_active, last_seen)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''), true, now())
  on conflict (session_id) do update
    set is_active = true, last_seen = now(),
        device_identifier = coalesce(excluded.device_identifier, public.user_sessions.device_identifier)
  returning id into new_id;

  return new_id;
end;
$function$

===END===
### register_session_soft(p_user_id uuid, p_session_id text, p_device_identifier text)
CREATE OR REPLACE FUNCTION public.register_session_soft(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  row_id bigint;
begin
  insert into public.user_sessions (user_id, session_id, device_identifier, is_active, last_seen)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''), true, now())
  on conflict (session_id) do update
    set is_active = true, last_seen = now(),
        device_identifier = coalesce(excluded.device_identifier, public.user_sessions.device_identifier)
  returning id into row_id;

  return row_id;
end;
$function$

===END===
### revoke_session(p_user_id uuid, p_session_id text, p_device_identifier text)
CREATE OR REPLACE FUNCTION public.revoke_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id
     and (
       p_session_id <> '' and session_id = p_session_id
       or (p_session_id = '' and p_device_identifier <> '' and device_identifier = p_device_identifier)
     );
end;
$function$

===END===
### sc_transfer(p_to_user uuid, p_amount integer, p_request uuid)
CREATE OR REPLACE FUNCTION public.sc_transfer(p_to_user uuid, p_amount integer, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb;
  v_min int; v_max int; v_daily int; v_hourly int; v_fee int;
  v_req uuid := coalesce(p_request, gen_random_uuid());
  v_to_prof public.profiles%rowtype;
  v_day_total int; v_hour_count int;
  v_out jsonb; v_in jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  v_cfg := coalesce((select c.value from public.server_config c where c.key = 'transfers'),
                    '{"min_sc":1,"max_sc":200,"daily_cap_sc":500,"hourly_count":10,"fee_sc":0}'::jsonb);
  if coalesce((v_cfg ->> 'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'TRANSFERS_DISABLED');
  end if;

  v_min := coalesce((v_cfg ->> 'min_sc')::int, 1);
  v_max := coalesce((v_cfg ->> 'max_sc')::int, 200);
  v_daily := coalesce((v_cfg ->> 'daily_cap_sc')::int, 500);
  v_hourly := coalesce((v_cfg ->> 'hourly_count')::int, 10);
  v_fee := coalesce((v_cfg ->> 'fee_sc')::int, 0);

  if p_to_user is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_RECIPIENT');
  end if;
  if p_to_user = v_me then
    return jsonb_build_object('ok', false, 'error', 'SELF_TRANSFER');
  end if;
  if p_amount is null or p_amount < v_min or p_amount > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AMOUNT',
                              'min', v_min, 'max', v_max);
  end if;

  select * into v_to_prof from public.profiles where id = p_to_user;
  if v_to_prof.id is null or not v_to_prof.is_activated then
    return jsonb_build_object('ok', false, 'error', 'RECIPIENT_NOT_ELIGIBLE');
  end if;

  -- Caps are counted from the LEDGER, which only records verified movements, so
  -- a failed or replayed transfer can never consume allowance.
  select coalesce(sum(greatest(-l.amount, 0)), 0) into v_day_total
    from public.smart_coin_ledger l
   where l.user_id = v_me
     and l.reason = 'sc_transfer_out'
     and l.status = 'verified'
     and l.created_at >= date_trunc('day', now());
  if v_day_total + p_amount > v_daily then
    return jsonb_build_object('ok', false, 'error', 'DAILY_CAP_REACHED',
                              'cap', v_daily, 'sentToday', v_day_total);
  end if;

  select count(*) into v_hour_count
    from public.smart_coin_ledger l
   where l.user_id = v_me
     and l.reason = 'sc_transfer_out'
     and l.status = 'verified'
     and l.created_at >= now() - interval '1 hour';
  if v_hour_count >= v_hourly then
    return jsonb_build_object('ok', false, 'error', 'HOURLY_CAP_REACHED',
                              'cap', v_hourly);
  end if;

  -- Serialise both wallets in a fixed order so two concurrent transfers between
  -- the same pair cannot deadlock.
  perform pg_advisory_xact_lock(hashtext('sc_xfer:' || least(v_me::text, p_to_user::text)));
  perform pg_advisory_xact_lock(hashtext('sc_xfer:' || greatest(v_me::text, p_to_user::text)));

  v_out := public._sc_apply(v_me, -(p_amount + v_fee), 'sc_transfer_out', 'transfer',
                            'spend', 'sc_transfer', v_req::text,
                            jsonb_build_object('to', p_to_user), v_req);
  -- `_sc_apply` returns the resulting balance under `balanceAfter` (and
  -- `balanceAfter` is null on an idempotent replay), so read THAT key - asking
  -- for `balance` silently returns null and the client cannot refresh its pill.
  if coalesce((v_out ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error',
                              coalesce(v_out ->> 'error', 'TRANSFER_FAILED'),
                              'balance', v_out ->> 'balanceAfter');
  end if;

  -- The credit uses a DERIVED id, so the two legs are separately idempotent:
  -- a replayed debit can never mint a second credit.
  v_in := public._sc_apply(p_to_user, p_amount, 'sc_transfer_in', 'transfer',
                           'earn', 'sc_transfer', v_req::text,
                           jsonb_build_object('from', v_me),
                           md5('sc_transfer_in:' || v_req::text)::uuid);
  if coalesce((v_in ->> 'ok')::boolean, false) is not true then
    raise exception 'TRANSFER_CREDIT_FAILED: %', coalesce(v_in ->> 'error', 'unknown');
  end if;

  return jsonb_build_object('ok', true, 'amount', p_amount, 'fee', v_fee,
                            'balance', v_out ->> 'balanceAfter',
                            'toBalance', v_in ->> 'balanceAfter');
end;
$function$

===END===
### session_is_active(p_user_id uuid, p_session_id text)
CREATE OR REPLACE FUNCTION public.session_is_active(p_user_id uuid, p_session_id text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce((
    select is_active from public.user_sessions
     where user_id = p_user_id and session_id = p_session_id
     order by created_at desc limit 1
  ), false);
$function$

===END===
### touch_session(p_user_id uuid, p_session_id text)
CREATE OR REPLACE FUNCTION public.touch_session(p_user_id uuid, p_session_id text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  update public.user_sessions set last_seen = now()
   where user_id = p_user_id and session_id = p_session_id;
$function$

===END===
