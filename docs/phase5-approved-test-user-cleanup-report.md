# Phase 5 Execution Report - Approved Test User Cleanup

**Date:** 2026-11-21T19:00:01.142Z
**Approval:** `APPROVE DELETE 57` (explicit user approval in chat)
**Target:** 57 test-domain accounts from Phase 1 manifest (`docs/_phase1-candidate-manifest.json`)
**Mode:** Controlled admin deletion via Supabase Auth Admin API; no RLS disabled; no unrelated data modified.

## Safety Rechecks Performed Before Deletion
- Rechecked all 57 manifest IDs/emails against live auth: 57 found, 0 missing, 0 bad domain. Saved: `docs/_phase5-live-recheck.json`.
- Rechecked financial/sensitive rows for candidates: smart_coin_ledger/payments/lecture_seat_bundles/lecture_seat_orders/wallet_pins all 0.
- Dependency impact precheck (candidate-owned/shared): groups 9 (non-candidate members 0), lecture classrooms 3 (non-candidate members 0), posts 25 (non-candidate reactions/comments/replies 0).
- Backups exported before deletion: `docs/_phase5-backup/*.json` (profiles, posts, groups, memberships, lecture, reports, etc.).

## Execution Results
- **Auth users deleted:** 57
- **Failures:** 0
- **Remaining approved candidates in auth:** 0 (verified post-run)
- **Total auth users after cleanup:** 60 (was 117 before deletion)

### Deleted Accounts
- anon-owner-88044612@apextest.local (b85e38b8-b295-45d8-949c-426ad43cd113)
- anon-owner-87653788@apextest.local (607d921c-3740-4e1b-83e6-5452f090bc2a)
- anon-u1-87653788@apextest.local (0d58ec4a-5ffa-402d-a893-6a81df38187a)
- anon-u1-88044612@apextest.local (92b312d2-9bcd-4ccf-8fe7-83e3009007ad)
- anon-u2-88044612@apextest.local (84df2f2d-5f62-4808-bb38-8caa2a993d0f)
- anon-u2-87653788@apextest.local (23f39f5b-cee2-4cf7-a4b4-399bd58a66b4)
- anon-endedowner-87653788@apextest.local (c73cbd72-f399-4f11-b135-28ad336b5ef7)
- anon-endedowner-88044612@apextest.local (33b5f7ec-c303-49b5-9d4f-f7901776b5ba)
- anon-vote0-87653788@apextest.local (2984bd27-7124-4ce9-9762-4e39f9107f92)
- anon-vote0-88044612@apextest.local (057ba2a6-83cd-46ad-9bbb-910ed175ce14)
- anon-waitowner-87653788@apextest.local (a5420f98-0263-49a0-a05e-ad21994b40a5)
- anon-waitowner-88044612@apextest.local (14c64cae-d906-431a-a482-0fef73b28d72)
- lec1793992420400@apextest.local (ff7cbdce-7119-4245-a99a-eb7506459fc7)
- lec1793992521234@apextest.local (f4a89164-878b-4bc9-a236-6e696dca39bc)
- lec1793992656352@apextest.local (042ad0c7-a9b8-496b-a66a-f9972cca0eca)
- anon-lockjoin-87653788@apextest.local (d289d6a3-eb86-4c9b-a78a-2fb380e46d27)
- anon-lockjoin-88044612@apextest.local (4d5fcc47-f1ab-4af4-ad2b-9d9a7a0cb6a3)
- anon-spectator-87653788@apextest.local (603b9a19-62d3-4664-96e5-acb8dd4b703f)
- anon-spectator-88044612@apextest.local (ee22929a-7a95-4d18-9549-5d001c7ac6a8)
- anon-v5488044612a-88044612@apextest.local (c6305fae-4b4d-4cfd-a828-7f5ab3328e36)
- anon-v5488044612b-88044612@apextest.local (0ed4a062-f12f-45ee-9f53-68cca22df4fb)
- eph87985308@apextest.local (dd516926-072c-4eda-af9a-8292e007e7f3)
- stu1793992422722@apextest.local (6a119503-237f-4d2f-9964-93b375c07b6f)
- stu1793992524159@apextest.local (5a09623f-0242-432c-a910-ab662e6dde96)
- stu1793992658868@apextest.local (8a83b0b0-2649-4f11-a22a-b49b9bd66473)
- anon-creator-87653788@apextest.local (b5cbb963-93ac-4509-abca-11bf3eb5df13)
- anon-creator-88044612@apextest.local (860518b1-9c53-4c24-b5d4-44daa576a1c7)
- anon-endedidle-87653788@apextest.local (dc2806f4-d9d4-44af-97ca-d140362fca15)
- anon-endedidle-88044612@apextest.local (adc2b599-361c-4e50-a6e8-feb21e0672aa)
- anon-fulljoin-87653788@apextest.local (abb83246-47a4-4c2e-95b5-4a28df67fd57)
- anon-fulljoin-88044612@apextest.local (40d9aebd-83f7-4625-a034-455a59d2f399)
- anon-outsider-87653788@apextest.local (92eeb8d4-029c-4312-964a-6d5342fa07a8)
- anon-outsider-88044612@apextest.local (a2807bcd-335d-4d77-8c85-680582673167)
- anon-v5488044612c-88044612@apextest.local (385b0d06-c1d4-4da2-8913-191460758fa7)
- anon-v5488044612d-88044612@apextest.local (a4b12319-819c-456c-97a8-02fd520dbd9a)
- anon-v5488044612t-88044612@apextest.local (ff26db86-cbaf-4b97-a0a8-773dafe375a0)
- anon-vote1-87653788@apextest.local (96e51e46-30ee-4712-b2b1-41544b46b900)
- anon-vote1-88044612@apextest.local (622744ce-1f94-4273-adee-e5a80c53d993)
- anon-vote2-87653788@apextest.local (941dbaa2-6fdf-4f87-9b85-9ba7174a821c)
- anon-vote2-88044612@apextest.local (41e82b2a-b0ca-4f47-b0b5-5edc92d1d746)
- anon-vote3-87653788@apextest.local (893d2c75-b99c-49fc-a6dd-c1ee4556547b)
- anon-vote3-88044612@apextest.local (1322543c-52cc-4c52-8d32-b4fb823060d3)
- anon-vote4-87653788@apextest.local (8cde267d-d152-4cb9-a9b8-1ee960778a17)
- anon-vote4-88044612@apextest.local (9399e345-0b72-480d-8d4e-28a7a3f4273c)
- anon-vote5-87653788@apextest.local (886865c5-76ba-4741-a317-bc774deddf1a)
- anon-vote5-88044612@apextest.local (797b0974-ad6d-41d3-961c-a8760265c089)
- anon-vote6-87653788@apextest.local (d83a5d94-2700-47fd-b7a1-ece429a287e6)
- anon-vote6-88044612@apextest.local (9da10703-bb60-4c0a-bf5e-1eb68435ec69)
- anon-vote7-87653788@apextest.local (ede3650e-6d19-44f5-8ed1-b2dd8cd997d2)
- anon-vote7-88044612@apextest.local (ecaf5468-cc7e-4655-9436-31d7182be975)
- anon-vote8-87653788@apextest.local (307f4cac-493c-41bd-bccf-272e6e1e3cb4)
- anon-vote8-88044612@apextest.local (ec0f4c7d-8eeb-44b7-924a-7d5034b93442)
- anon-vote9-87653788@apextest.local (0ca2803d-9e0c-4321-a5ba-9eb1e761323a)
- anon-vote9-88044612@apextest.local (1edca5bc-37c7-402b-8390-7163b4105758)
- anon-waitidle-87653788@apextest.local (e63f0fa2-31ca-42b8-8f0f-5dc2e143da75)
- anon-waitidle-88044612@apextest.local (9c110154-10f9-4b79-a654-aa248409cbcc)
- apextest@test.com (4ce42934-a34c-4727-b540-c7265af13107)

### Failures / Skips
- None

## Post-Deletion Cleanup
- Storage user-folder cleanup checked buckets: avatars, receipts, branding, disputes-proof, uploads, sounds. Entries removed: 0; errors: 0. Log: `docs/_phase5-storage-cleanup.json`.
- Residual approved-user rows check: see residual log.
- Residual log: `docs/_phase5-residual-check.json` (note: community_reports has no target_user_id column; reporter_id checked = 0).

## FK/Cascade Notes
- Deletion used Supabase Auth Admin API (`auth.admin.deleteUser`), which applies database FK behavior. Impact was prechecked; candidate-owned groups/classrooms/posts had no non-candidate dependents in checked tables.
- This operation is **not fully transactional across Auth/DB/Storage**. Backups were exported, but full restore requires manual replay/import and may be constrained by FK order.

## Recovery Limitations
- Auth deletions are irreversible through normal API. Restore would require recreating auth users (new IDs unless carefully restored via admin SQL) and replaying backed-up rows in dependency order.
- Backup files are local workspace exports only, not a Supabase PITR snapshot.
- No storage objects were removed for these users (none found in checked bucket user folders).

## Verification
- Precheck: `docs/_phase5-live-recheck.json`
- Impact: `docs/_phase5-impact.json`
- Deletion log: `docs/_phase5-deletion-log.json`
- Residual: `docs/_phase5-residual-check.json`
- Storage: `docs/_phase5-storage-cleanup.json`
