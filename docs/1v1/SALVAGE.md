# SALVAGE (v117 paused)

v117 is **PAUSED - not the basis**. The 1v1 bank is `public.blitz_duel_questions`, not `public.questions`. v118 (`v_competitive_base` security_invoker) is independent and stays.

## Carries over
- **Single transaction**: migrations wrap DDL/DML in `BEGIN; ... COMMIT;`; rollback has own transaction.
- **Grant restoration**: after each recreated function/view, `REVOKE ALL ... FROM PUBLIC`, `REVOKE ALL ... FROM anon`, `GRANT ... TO authenticated`, `GRANT ... TO service_role` as live/proven. Final DO/assertion for exactly-one-overload and no anon execute where intended.
- **Exactly-one-overload assertion**: post-migration DO block checks touched function overload count = 1 (after dropping old signatures in same tx) and raises exception on drift.
- **Script-generated rollback**: rollback rebuilt from fresh live `pg_get_functiondef`/owner/secdef/vol/proacl snapshot by script, not hand-edited; static text compare proof (v117 proof: 6/6 identical in `docs/1v1/_v117-rollback-def-check.json`).
- **Challenge rule**: challenger course wins; invite stores course; `arena_invite_respond` takes no client course and uses stored invite course; `NO_QUESTIONS` on respond leaves invite pending; no reject-on-different-courses rule.
- **Dry-run scaffolding**: write-only `scripts/drafts/dryrun-v117-v118.sql` pattern - SET LOCAL lock/statement timeout, fingerprints temp table, apply migrations without own BEGIN/COMMIT, run checks, rollback, assert fingerprints equal, end with `RAISE EXCEPTION 'DRYRUN_REPORT: ...'`; no COMMIT. Run only on test project with explicit approval.

## Do not carry over
- `public.questions` as 1v1 source / NMCN+exam_framework filter path for Arena board/grading.
- Any FON mapping change pending `FON OK/FON HIDE` decision; `scripts/drafts/v117-fon-block.sql` marked obsolete.
