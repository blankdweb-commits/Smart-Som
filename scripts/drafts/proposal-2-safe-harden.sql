-- DRAFT ONLY - DO NOT APPLY WITHOUT REVIEW
-- SAFE TO HARDEN: sc_transfer already uses auth.uid() as sender.
-- This draft only reasserts the existing guard and exact grants; no signature change.
-- Verify against live pg_get_functiondef before any apply.

-- CREATE OR REPLACE FUNCTION public.sc_transfer(p_to_user uuid, p_amount integer, p_request uuid DEFAULT NULL::uuid)
-- ... keep live body, ensure: v_me uuid := auth.uid(); if v_me is null then raise/return unauthorized; ...
-- REVOKE ALL ON FUNCTION public.sc_transfer(uuid,integer,uuid) FROM PUBLIC, anon;
-- GRANT EXECUTE ON FUNCTION public.sc_transfer(uuid,integer,uuid) TO authenticated, service_role;
