# TEST-PARITY

Date: 2026-11-28
Branch: fix/arena-investor-round @ 9d596d2 (worktree dirty; read-only audit)

## Targets (masked)
- Live: `urhc...vd` (SELECT-only, `scripts/dev/sql-live-readonly.mjs`)
- Test: `nsku...cs` (`scripts/dev/sql-test.mjs`)

## Summary
- **NOT PARITY OK / NOT READY FOR T5-T8**.
- Live has arena/competitive schema and v120-era function signatures in place.
- Test appears empty for arena/competitive 1v1: no `public.competitive_matches`, `public.blitz_duel_questions`, `public.questions`, `public.arena_invites`; no arena/competitive functions found. Migration history table `supabase_migrations.schema_migrations` not accessible/found via Management API on either target (42P01).

## Evidence

### Live
- Tables present: `arena_invites`, `blitz_duel_questions`, `competitive_matches`, `questions`.
- `competitive_matches` columns include wager/ready/flow/disconnect fields; **no `course` column**.
- `blitz_duel_questions` has question/subject/topic/content_hash columns; **no `course` column**.
- Functions: `arena_create_match(mode,stake,opponent_id,bot,practice)`, `arena_enqueue(mode,stake,format)`, `arena_invite(to_user,stake)`, `arena_invite_respond(invite_id,accept)`, `arena_state(match_id)`, `arena_answer(match_id,question_index,selected,double,skipped)`, `_arena_board(count)`, `_arena_create_match_core(mode,stake,opponent_id,bot,practice)`, `_arena_bot_turn(match_id,index)`, `_cm_serve_questions(ids jsonb)`.
- Missing vs expected v120: `arena_courses`, `arena_history`, course arg on create/enqueue/invite, course-aware serve/create core not confirmed.
- Extensions: `pgcrypto`, `supabase_vault`, `uuid-ossp`.

### Test
- Arena/competitive tables: **none found** (`to_regclass` all null).
- Arena/competitive functions: **none found**.
- Extensions: `pg_stat_statements`, `pgcrypto`, `plpgsql`, `supabase_vault`, `uuid-ossp`.

## Blockers / Required before T5
1. **Schema parity missing**: TEST lacks competitive/arena tables/functions/question bank needed for 1v1 e2e.
2. **Migration history inaccessible** via Management API path (`supabase_migrations.schema_migrations` 42P01).
3. **Data parity impossible now**: no blitz_duel_questions/questions on TEST.
4. Need explicit decision: bootstrap/parity TEST (Round 6 steps 0-4, TEST only) or provide prepared parity TEST. Do not apply v118-v120 blindly without dependency/parity baseline and fresh live defs.

## Safe next action
- If approved: build TEST-only parity/bootstrap plan and staged apply on TEST with rollback scripts, starting only after dependency audit and fresh live defs.