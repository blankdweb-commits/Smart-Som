# CHALLENGE-EDGE-CASES (P5F)

| Edge case | Handling | File/line or SQL |
|---|---|---|
| Challenged player in a match or queue | `arena_invite` rejects target with active/waiting/ready match as `OPPONENT_BUSY` (live behavior preserved in v117/v120 draft). Queue pairing only considers waiting rows same course; invite/create core checks active match. | `scripts/migration-v117-arena-course-filter.sql` invite target-active-match check; live `docs/1v1/_live-arena_invite__p_to_user_uuid_p_stake_integer.sql`; P5B draft must preserve. |
| Invite expires | Invite expiry window from `_arena_rules().invite_expiry_seconds` (default 600). `arena_invite_respond` checks/responds expired as `INVITE_EXPIRED` and marks invite expired; `arena_invites_list` sweeps expired pending invites. `expiresAt` exposed to client. | `scripts/migration-v117-arena-course-filter.sql` respond/list; `docs/1v1/CHALLENGE-FLOW.md`; live `arena_invites_list` def. |
| Challenged player blocked or unfriended | `arena_invite` checks `_blocked_between` and returns `BLOCKED`. | live `arena_invite` def; preserved in v117 draft. |
| Invitee accepts after the challenger left | `arena_create_match`/core validates opponent availability/balance; respond maps failures. If challenger unavailable/insufficient, invite response returns terminal error and invite is declined/expired per mapping; no coins moved before match creation. Needs disposable-env test. | `scripts/migration-v117-arena-course-filter.sql` respond create+error mapping; `arena_create_match`/core defs. |
| Two players challenge each other at the same time with different courses | Existing open-pair guard returns `INVITE_ALREADY_OPEN` when pending invite exists in either direction. Each invite stores its own challenger course; no counter-pick. Accept uses stored invite.course only. | live `arena_invite` open-pair check; v117/v120 draft. |
| The course has fewer than 40 valid rows | `_arena_board`/create path returns `NO_QUESTIONS` when mapped subject has <40 valid rows. `arena_invite` prechecks and returns `NO_QUESTIONS`; `arena_invite_respond` on `NO_QUESTIONS` leaves invite pending (B2 rule). | `scripts/migration-v117-arena-course-filter.sql` invite precheck/respond `NO_QUESTIONS`; P5B draft. |

## Notes
- Challenge rule: challenger course wins; invitee cannot change course on respond. Client patch provides switch-prompt copy, but server ignores client course on respond.
- Any P5B draft must keep these behaviors and be verified in test project before live.
