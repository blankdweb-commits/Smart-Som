-- DRAFT ONLY - DO NOT APPLY ON LIVE
-- Proposal #5: least-privilege grants. Audit RLS and app call paths before applying.

begin;
-- Profiles: remove dangerous broad grants; keep minimum needed.
revoke truncate, references, trigger on table public.profiles from anon, authenticated;
-- revoke insert, delete on table public.profiles from anon, authenticated; -- only if app does not need
-- grant select, update on table public.profiles to authenticated;

-- Ledger/transactions: client should generally not write directly.
revoke truncate, references, trigger, insert, update, delete on table public.smart_coin_ledger from anon, authenticated;
revoke truncate, references, trigger, insert, update, delete on table public.transactions from anon, authenticated;
-- grant select on table public.smart_coin_ledger to authenticated;
-- grant select on table public.transactions to authenticated;

-- Repeat per table after RLS + RPC audit.
commit;
