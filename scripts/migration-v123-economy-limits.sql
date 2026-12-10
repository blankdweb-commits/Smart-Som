-- ###########################################################################
-- migration-v123-economy-limits.sql
--
-- THREE OPERATOR DECISIONS, applied to the v81 economy:
--
--   1. TRANSFERS ARE ALLOWED BETWEEN EVERYONE. sc_transfer refused any
--      recipient whose profiles.is_activated was false (v81:134). With only a
--      handful of activated accounts that refused almost every real send -
--      and since v122 the search lists every scholar, so the picker offered
--      people the transfer then rejected. A registered account is a real
--      recipient; activation governs what you can DO on the platform, not
--      whether your wallet can receive.
--
--   2. THE DAILY TRANSFER CAP IS 50 SC (was 500). The per-transfer max
--      (200 SC), hourly count (10) and fee (0) are unchanged.
--
--   3. A FIRST WORLD-BANK LOAN IS A STARTER: at most 6 SC (1..6). The
--      configured range (10..200 SC) applies once the borrower has taken a
--      loan before. The bank is a real wallet, so this limits exposure to a
--      brand-new borrower without changing any interest or repayment rule.
--
-- Idempotent: create-or-replace, a guarded config update, re-asserted ACLs.
-- No rows are deleted; the only data change is the one server_config key.
-- ###########################################################################

-- ###########################################################################
-- 1. sc_transfer - any registered recipient
-- ###########################################################################
--
-- Body is the v81 body verbatim except the recipient gate: a missing profile
-- is INVALID_RECIPIENT, and activation is no longer consulted. Caps, the
-- fixed-order advisory locks and the separately-idempotent debit/credit legs
-- are untouched.
create or replace function public.sc_transfer(
  p_to_user uuid,
  p_amount integer,
  p_request uuid default null
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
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
                    '{"min_sc":1,"max_sc":200,"daily_cap_sc":50,"hourly_count":10,"fee_sc":0}'::jsonb);
  if coalesce((v_cfg ->> 'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'TRANSFERS_DISABLED');
  end if;

  v_min := coalesce((v_cfg ->> 'min_sc')::int, 1);
  v_max := coalesce((v_cfg ->> 'max_sc')::int, 200);
  v_daily := coalesce((v_cfg ->> 'daily_cap_sc')::int, 50);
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

  -- v123: the recipient only has to EXIST. is_activated is deliberately not
  -- checked - see the header.
  select * into v_to_prof from public.profiles where id = p_to_user;
  if v_to_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_RECIPIENT');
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
  -- `balanceAfter` is null on an idempotent replay), so read THAT key.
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
$$;

revoke all on function public.sc_transfer(uuid, integer, uuid) from public, anon;
grant execute on function public.sc_transfer(uuid, integer, uuid) to authenticated, service_role;

-- ###########################################################################
-- 2. worldbank_borrow - a first loan is capped at 6 SC
-- ###########################################################################
--
-- Body is the v81 body except the amount window: while the borrower has NO
-- worldbank_loans row at all, the range is 1..6 SC; afterwards it is the
-- configured min_sc..max_sc. Everything else (one active loan, outstanding
-- cap, bank wallet debit, idempotent derived credit, loan row) is unchanged.
create or replace function public.worldbank_borrow(p_amount integer, p_request uuid default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb;
  v_min int; v_max int; v_pct int; v_days int;
  v_first_loan boolean;
  v_eff_min int; v_eff_max int;
  v_outstanding int; v_active int;
  v_bank uuid;
  v_bank_balance int;
  v_req uuid := coalesce(p_request, gen_random_uuid());
  v_loan bigint;
  v_interest int;
  v_out jsonb;
  v_disburse jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  v_cfg := coalesce((select c.value from public.server_config c where c.key = 'world_bank'),
                    '{"min_sc":10,"max_sc":200,"interest_pct":10,"term_days":7,
                      "max_outstanding_sc":400,"max_active_loans":1,"capital_sc":10000}'::jsonb);
  if coalesce((v_cfg ->> 'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'WORLD_BANK_DISABLED');
  end if;

  v_min := coalesce((v_cfg ->> 'min_sc')::int, 10);
  v_max := coalesce((v_cfg ->> 'max_sc')::int, 200);
  v_pct := coalesce((v_cfg ->> 'interest_pct')::int, 10);
  v_days := coalesce((v_cfg ->> 'term_days')::int, 7);

  -- v123: a starter loan for a new borrower. A row in worldbank_loans (even a
  -- repaid one) means the borrower is no longer new.
  select not exists (
           select 1 from public.worldbank_loans where user_id = v_me
         ) into v_first_loan;
  v_eff_min := case when v_first_loan then 1 else v_min end;
  v_eff_max := case when v_first_loan then least(v_max, 6) else v_max end;

  if p_amount is null or p_amount < v_eff_min then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AMOUNT',
                              'min', v_eff_min, 'max', v_eff_max, 'firstLoan', v_first_loan);
  end if;
  if p_amount > v_eff_max then
    return jsonb_build_object('ok', false,
                              'error', case when v_first_loan then 'FIRST_LOAN_CAP' else 'INVALID_AMOUNT' end,
                              'min', v_eff_min, 'max', v_eff_max, 'firstLoan', v_first_loan);
  end if;

  select id into v_bank
    from public.profiles
   where role = 'super_admin'
   order by created_at
   limit 1;
  if v_bank is null then
    return jsonb_build_object('ok', false, 'error', 'BANK_UNAVAILABLE');
  end if;

  -- One active loan per borrower, and a total outstanding cap.
  select count(*) into v_active
    from public.worldbank_loans
   where user_id = v_me and status = 'active';
  if v_active >= coalesce((v_cfg ->> 'max_active_loans')::int, 1) then
    return jsonb_build_object('ok', false, 'error', 'LOAN_LIMIT_REACHED');
  end if;

  select coalesce(sum(principal), 0) into v_outstanding
    from public.worldbank_loans
   where user_id = v_me and status = 'active';
  if v_outstanding + p_amount > coalesce((v_cfg ->> 'max_outstanding_sc')::int, 400) then
    return jsonb_build_object('ok', false, 'error', 'OUTSTANDING_CAP_REACHED',
                              'outstanding', v_outstanding,
                              'cap', coalesce((v_cfg ->> 'max_outstanding_sc')::int, 400));
  end if;

  perform pg_advisory_xact_lock(hashtext('worldbank_user:' || v_me::text));
  perform pg_advisory_xact_lock(hashtext('worldbank_bank'));

  v_out := public._sc_apply(v_bank, -p_amount, 'worldbank_disburse', 'world_bank',
                            'spend', 'world_bank', v_req::text,
                            jsonb_build_object('borrower', v_me), v_req);
  if coalesce((v_out ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error', 'BANK_EMPTY',
                              'balance', v_out ->> 'balanceAfter');
  end if;

  -- THE BORROWER MUST BE CREDITED (v81: a version that only debited the bank
  -- destroyed the principal). The credit uses a DERIVED client_request_id so
  -- the two legs are separately idempotent.
  v_disburse := public._sc_apply(v_me, p_amount, 'worldbank_loan', 'world_bank',
                                 'earn', 'world_bank', v_req::text,
                                 jsonb_build_object('bank', v_bank),
                                 md5('worldbank_loan:' || v_req::text)::uuid);
  if coalesce((v_disburse ->> 'ok')::boolean, false) is not true then
    raise exception 'WORLD_BANK_DISBURSE_FAILED: %', coalesce(v_disburse ->> 'error', 'unknown');
  end if;

  v_interest := round(p_amount * v_pct / 100.0);
  insert into public.worldbank_loans (user_id, principal, interest_pct, interest_sc, due_at, status, client_request_id)
  values (v_me, p_amount, v_pct, v_interest,
          now() + make_interval(days => v_days), 'active', v_req)
  on conflict (user_id, client_request_id) do nothing
  returning id into v_loan;

  if v_loan is null then
    raise exception 'WORLD_BANK_REPLAY';
  end if;

  select coalesce(smart_coins, 0) into v_bank_balance
    from public.profiles where id = v_bank;

  return jsonb_build_object('ok', true, 'loanId', v_loan, 'principal', p_amount,
                            'interestSc', v_interest, 'dueInDays', v_days,
                            'dueAt', (now() + make_interval(days => v_days)),
                            'balance', v_disburse ->> 'balanceAfter',
                            'bankBalance', v_bank_balance,
                            'firstLoan', v_first_loan);
end;
$$;

revoke all on function public.worldbank_borrow(integer, uuid) from public, anon;
grant execute on function public.worldbank_borrow(integer, uuid) to authenticated, service_role;

-- ###########################################################################
-- 3. The daily transfer cap: 500 -> 50
-- ###########################################################################
update public.server_config
   set value = jsonb_set(value, '{daily_cap_sc}', '50'::jsonb)
 where key = 'transfers'
   and coalesce((value ->> 'daily_cap_sc')::int, 500) <> 50;

notify pgrst, 'reload schema';
