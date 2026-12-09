-- TEST ONLY. REPO-DERIVED, UNVERIFIED against LIVE. Never apply to LIVE.

-- provenance arena_rules:
--   scripts/migration-v63-arena-escrow-lifecycle.sql:183 (base insert)
--   scripts/migration-v64-arena-wallet-practice-presence.sql:45 (|| grace/presence/stake_fixed/practice_stake)
--   scripts/migration-v64-arena-wallet-practice-presence.sql:1064 (|| invite_ttl_seconds)
--   scripts/migration-v78-arena-invites.sql:29 (jsonb_set invite_expiry_seconds=600)
--   scripts/migration-v90-arena-no-activity.sql:59 (jsonb_set no_activity_seconds=30)
INSERT INTO public.server_config (key, value) VALUES ('arena_rules', '{"format":"blitz","question_count":40,"duration_seconds":90,"stakes":[1,2,5,10,20],"grace_seconds":15,"heartbeat_gap_seconds":10,"no_show_seconds":120,"ready_timeout_seconds":120,"double_max":2,"score":{"correct":1,"correct_double":2,"incorrect":0,"incorrect_double":0,"skip":0},"presence_window_seconds":90,"stake_fixed":2,"practice_stake":0,"invite_ttl_seconds":60,"invite_expiry_seconds":600,"no_activity_seconds":30}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance arena_bot_rules:
--   scripts/migration-v86-arena-bot-winrates.sql:49 (insert/on conflict do update)
INSERT INTO public.server_config (key, value) VALUES ('arena_bot_rules', '{"win_rates":{"house":0.4,"zainab":0.6,"apollo":0.9},"accuracy":{"win":0.93,"lose":0.42}}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance arena_treasury:
--   scripts/migration-v63-arena-escrow-lifecycle.sql:183 (insert/on conflict do update)
INSERT INTO public.server_config (key, value) VALUES ('arena_treasury', '{"user_id":null}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance blitz_duel:
--   scripts/migration-v101-blitz-duel.sql:47 (insert/on conflict do nothing)
INSERT INTO public.server_config (key, value) VALUES ('blitz_duel', '{"stake_sc":2,"win_payout_sc":4,"draw_refund_sc":2,"match_seconds":90,"default_pace":6,"min_pace":3,"max_pace":12,"question_count":32,"bot_accuracy":0.7,"bot_min_interval_ms":3500,"bot_max_interval_ms":7500,"bot_flow_min_ms":8000,"bot_flow_max_ms":16000,"rate_create_per_min":5,"rate_answer_per_min":30,"rate_skip_per_min":30,"rate_flow_per_min":10}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance economy:
--   scripts/migration-v80-economy-sc-earn-faucets-loan.sql:35 (insert/merge ||)
INSERT INTO public.server_config (key, value) VALUES ('economy', '{"passive_faucets_enabled":false,"premium_bonus_sc":30,"duel_wins_enabled":true,"transfers_enabled":true}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance transfers:
--   scripts/migration-v81-transfers-world-bank.sql:21 (insert/merge ||)
INSERT INTO public.server_config (key, value) VALUES ('transfers', '{"min_sc":1,"max_sc":200,"daily_cap_sc":500,"hourly_count":10,"fee_sc":0,"enabled":true}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance world_bank:
--   scripts/migration-v81-transfers-world-bank.sql:21 (insert/merge ||)
INSERT INTO public.server_config (key, value) VALUES ('world_bank', '{"min_sc":10,"max_sc":200,"interest_pct":10,"term_days":7,"max_outstanding_sc":400,"max_active_loans":1,"capital_sc":10000,"enabled":true}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance loan:
--   scripts/migration-v50-loan-shark.sql:38 (base insert/full replace)
--   scripts/migration-v80-economy-sc-earn-faucets-loan.sql:132 (jsonb_set shark_require_balance_sc=250)
INSERT INTO public.server_config (key, value) VALUES ('loan', '{"normal_max_active_loans":3,"shark_max_active_loans":10,"interest_pct":10,"repayment_window_hours":48,"shark_license_fee_sc":500,"shark_require_balance_sc":250,"min_principal_sc":1,"max_principal_sc":100000}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();

-- provenance social_loans:
--   scripts/migration-v109-rival-loans.sql:26 (insert; on conflict updates description only)
INSERT INTO public.server_config (key, value) VALUES ('social_loans', '{"enabled":true,"min_principal_sc":5,"max_principal_sc":50,"min_interest_pct":0,"max_interest_pct":25,"min_term_days":1,"max_term_days":14,"borrower_max_active":1,"lender_max_active":3,"lender_max_outstanding_sc":100,"pending_expiry_hours":72,"grace_hours":24}'::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();
