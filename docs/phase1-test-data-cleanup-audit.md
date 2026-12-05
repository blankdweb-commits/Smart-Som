# PolyNurse Phase 1 - Test/Demo User & Data Audit (READ ONLY)

**Date:** 2026-11-21T18:47:17.227Z
**Mode:** PHASE 1 INSPECT ONLY. No production data mutated, archived, deleted, or anonymized.
**Supabase project ref:** `urhcvdcpxhxmmnavkcvd` (from `.env` SUPABASE_URL). **Environment not independently proven as production/staging by code alone; treat as live/active until confirmed.**

## Scope/Method
- Inspected repo config: `.env` (names only, values redacted in this report), `api/_utils.js`, `src/utils/supabase.js`, scripts, migrations, RLS/openapi snapshot.
- Inspected live DB via Supabase service-role/admin API (read-only queries): auth users, profiles, selected table counts, candidate dependency counts, storage bucket listing.
- Used existing cleanup scripts as evidence only: `scripts/cleanup-test-users.mjs` (test domains: test.local/apextest.local/apexscholars.test), `cleanup-duel-orphans.mjs`, `_probe-v99-cleanup.mjs`.
- Did **not** run destructive scripts. Did **not** disable RLS. Did **not** modify schema/data.

## A. Initial Audit Counts

| Item | Count | Notes |
|---|---:|---|
| Total auth users | 117 | `auth.admin.listUsers` |
| Confirmed test/demo candidates (domain evidence) | 57 | Domains: apextest.local, test.local, apexscholars.test, test.com. Includes 3 admin-role lecture e2e accounts - **manual review required** |
| Probable test users requiring review | 3 | `lec1793992420400@apextest.local`, `lec1793992521234@apextest.local`, `lec1793992656352@apextest.local` (role=admin, activated, lecture classroom owners) |
| Protected genuine/protected users (non-test-domain) | 60 | Includes gmail/yahoo/mark.com/admin@apexscholars.com; no deletion candidates |
| Unclassified users | 0 | All users classified by domain+profile evidence; still require manifest approval before any action |
| Demo/seeded records (user-linked) | 25 posts, 14 study_group_members, 9 study_groups, 6 lecture_classroom_members, 3 lecture_classrooms, 2 anonymous_spectators, 2 community_reports, 1 reaction | For candidate accounts only; may affect shared objects |
| Orphaned records | 0 auth/profile orphans detected | `profiles` without auth: 0; auth without profile: 0. Deeper orphan scan required in Phase 3 |
| Financially sensitive candidate accounts | 0 with SC/payments/ledger rows | Candidate SC ledger/payments/seat bundles/orders: 0 rows; still recheck before delete |

## Environment / Security Observations
- `.env` contains Supabase/Paystack/VAPID/Cloudflare/R2 keys locally (redacted here). Service-role key presence means cleanup could be destructive if misused; no keys exposed in report.
- API uses service-role admin client (`api/_utils.js`) and CORS allowlist; browser uses publishable/anon key.
- RLS/migrations exist extensively under `scripts/migration-v*.sql`; schema snapshot `docs/db-snapshot-post-v114.sql` present. Full RLS policy audit needed before Phase 5.

## Candidate Account Manifest (Dry-run, no action)

| Email | User ID | Role | Activated | SC | Related rows (excl profile) | Related detail | Classification | Proposed action |
|---|---|---|---:|---:|---:|---|---|---|
| anon-owner-88044612@apextest.local | b85e38b8-b295-45d8-949c-426ad43cd113 | student | no | 0 | 8 | community_posts.author_id=3, study_group_members.user_id=2, study_groups.creator_id=3 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-owner-87653788@apextest.local | 607d921c-3740-4e1b-83e6-5452f090bc2a | student | no | 0 | 7 | community_posts.author_id=3, study_group_members.user_id=2, study_groups.creator_id=2 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-u1-87653788@apextest.local | 0d58ec4a-5ffa-402d-a893-6a81df38187a | student | no | 0 | 6 | community_posts.author_id=4, study_group_members.user_id=1, community_reports.reporter_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-u1-88044612@apextest.local | 92b312d2-9bcd-4ccf-8fe7-83e3009007ad | student | no | 0 | 6 | community_posts.author_id=4, study_group_members.user_id=1, community_reports.reporter_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-u2-88044612@apextest.local | 84df2f2d-5f62-4808-bb38-8caa2a993d0f | student | no | 0 | 4 | community_posts.author_id=3, study_group_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-u2-87653788@apextest.local | 23f39f5b-cee2-4cf7-a4b4-399bd58a66b4 | student | no | 0 | 3 | community_posts.author_id=2, study_group_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-endedowner-87653788@apextest.local | c73cbd72-f399-4f11-b135-28ad336b5ef7 | student | no | 0 | 2 | study_group_members.user_id=1, study_groups.creator_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-endedowner-88044612@apextest.local | 33b5f7ec-c303-49b5-9d4f-f7901776b5ba | student | no | 0 | 2 | study_group_members.user_id=1, study_groups.creator_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote0-87653788@apextest.local | 2984bd27-7124-4ce9-9762-4e39f9107f92 | student | no | 0 | 2 | community_posts.author_id=2 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote0-88044612@apextest.local | 057ba2a6-83cd-46ad-9bbb-910ed175ce14 | student | no | 0 | 2 | community_posts.author_id=2 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-waitowner-87653788@apextest.local | a5420f98-0263-49a0-a05e-ad21994b40a5 | student | no | 0 | 2 | study_group_members.user_id=1, study_groups.creator_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-waitowner-88044612@apextest.local | 14c64cae-d906-431a-a482-0fef73b28d72 | student | no | 0 | 2 | study_group_members.user_id=1, study_groups.creator_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| lec1793992420400@apextest.local | ff7cbdce-7119-4245-a99a-eb7506459fc7 | admin | yes | 0 | 2 | lecture_classroom_members.user_id=1, lecture_classrooms.owner_id=1 | Category B - Probable test, MANUAL REVIEW REQUIRED | Hold for explicit manual approval |
| lec1793992521234@apextest.local | f4a89164-878b-4bc9-a236-6e696dca39bc | admin | yes | 0 | 2 | lecture_classroom_members.user_id=1, lecture_classrooms.owner_id=1 | Category B - Probable test, MANUAL REVIEW REQUIRED | Hold for explicit manual approval |
| lec1793992656352@apextest.local | 042ad0c7-a9b8-496b-a66a-f9972cca0eca | admin | yes | 0 | 2 | lecture_classroom_members.user_id=1, lecture_classrooms.owner_id=1 | Category B - Probable test, MANUAL REVIEW REQUIRED | Hold for explicit manual approval |
| anon-lockjoin-87653788@apextest.local | d289d6a3-eb86-4c9b-a78a-2fb380e46d27 | student | no | 0 | 1 | study_group_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-lockjoin-88044612@apextest.local | 4d5fcc47-f1ab-4af4-ad2b-9d9a7a0cb6a3 | student | no | 0 | 1 | study_group_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-spectator-87653788@apextest.local | 603b9a19-62d3-4664-96e5-acb8dd4b703f | student | no | 0 | 1 | anonymous_spectators.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-spectator-88044612@apextest.local | ee22929a-7a95-4d18-9549-5d001c7ac6a8 | student | no | 0 | 1 | anonymous_spectators.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-v5488044612a-88044612@apextest.local | c6305fae-4b4d-4cfd-a828-7f5ab3328e36 | student | no | 0 | 1 | community_posts.author_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-v5488044612b-88044612@apextest.local | 0ed4a062-f12f-45ee-9f53-68cca22df4fb | student | no | 0 | 1 | community_post_reactions.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| eph87985308@apextest.local | dd516926-072c-4eda-af9a-8292e007e7f3 | student | no | 0 | 1 | community_posts.author_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| stu1793992422722@apextest.local | 6a119503-237f-4d2f-9964-93b375c07b6f | student | yes | 0 | 1 | lecture_classroom_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| stu1793992524159@apextest.local | 5a09623f-0242-432c-a910-ab662e6dde96 | student | yes | 0 | 1 | lecture_classroom_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| stu1793992658868@apextest.local | 8a83b0b0-2649-4f11-a22a-b49b9bd66473 | student | yes | 0 | 1 | lecture_classroom_members.user_id=1 | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-creator-87653788@apextest.local | b5cbb963-93ac-4509-abca-11bf3eb5df13 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-creator-88044612@apextest.local | 860518b1-9c53-4c24-b5d4-44daa576a1c7 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-endedidle-87653788@apextest.local | dc2806f4-d9d4-44af-97ca-d140362fca15 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-endedidle-88044612@apextest.local | adc2b599-361c-4e50-a6e8-feb21e0672aa | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-fulljoin-87653788@apextest.local | abb83246-47a4-4c2e-95b5-4a28df67fd57 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-fulljoin-88044612@apextest.local | 40d9aebd-83f7-4625-a034-455a59d2f399 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-outsider-87653788@apextest.local | 92eeb8d4-029c-4312-964a-6d5342fa07a8 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-outsider-88044612@apextest.local | a2807bcd-335d-4d77-8c85-680582673167 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-v5488044612c-88044612@apextest.local | 385b0d06-c1d4-4da2-8913-191460758fa7 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-v5488044612d-88044612@apextest.local | a4b12319-819c-456c-97a8-02fd520dbd9a | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-v5488044612t-88044612@apextest.local | ff26db86-cbaf-4b97-a0a8-773dafe375a0 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote1-87653788@apextest.local | 96e51e46-30ee-4712-b2b1-41544b46b900 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote1-88044612@apextest.local | 622744ce-1f94-4273-adee-e5a80c53d993 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote2-87653788@apextest.local | 941dbaa2-6fdf-4f87-9b85-9ba7174a821c | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote2-88044612@apextest.local | 41e82b2a-b0ca-4f47-b0b5-5edc92d1d746 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote3-87653788@apextest.local | 893d2c75-b99c-49fc-a6dd-c1ee4556547b | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote3-88044612@apextest.local | 1322543c-52cc-4c52-8d32-b4fb823060d3 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote4-87653788@apextest.local | 8cde267d-d152-4cb9-a9b8-1ee960778a17 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote4-88044612@apextest.local | 9399e345-0b72-480d-8d4e-28a7a3f4273c | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote5-87653788@apextest.local | 886865c5-76ba-4741-a317-bc774deddf1a | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote5-88044612@apextest.local | 797b0974-ad6d-41d3-961c-a8760265c089 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote6-87653788@apextest.local | d83a5d94-2700-47fd-b7a1-ece429a287e6 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote6-88044612@apextest.local | 9da10703-bb60-4c0a-bf5e-1eb68435ec69 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote7-87653788@apextest.local | ede3650e-6d19-44f5-8ed1-b2dd8cd997d2 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote7-88044612@apextest.local | ecaf5468-cc7e-4655-9436-31d7182be975 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote8-87653788@apextest.local | 307f4cac-493c-41bd-bccf-272e6e1e3cb4 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote8-88044612@apextest.local | ec0f4c7d-8eeb-44b7-924a-7d5034b93442 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote9-87653788@apextest.local | 0ca2803d-9e0c-4321-a5ba-9eb1e761323a | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-vote9-88044612@apextest.local | 1edca5bc-37c7-402b-8390-7163b4105758 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-waitidle-87653788@apextest.local | e63f0fa2-31ca-42b8-8f0f-5dc2e143da75 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| anon-waitidle-88044612@apextest.local | 9c110154-10f9-4b79-a654-aa248409cbcc | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |
| apextest@test.com | 4ce42934-a34c-4727-b540-c7265af13107 | student | no | 0 | 0 | profile only | Category A - Confirmed test/demo (domain+evidence; dry-run only) | Candidate for approved cleanup (no action taken) |

## Special Cases / Protected/Review
- **`admin@apexscholars.com`** (super_admin, activated, SC 10372) - PROTECTED, genuine/admin.
- **`blankdweb@mark.com`** (student, activated, SC 28, identity "Pablo Da Escobar", has uploads in storage bucket `uploads/1de5bb28-85c4-4572-90d1-96040e9e7de3/*`) - PROTECTED unless explicit evidence provided; not test-domain.
- **`apextest@test.com`** - test.com domain, student, no related rows, SC 0; Category A candidate but still needs explicit approval.
- **Lecture e2e admin accounts (3)** - created by e2e on apextest.local but role=admin and own lecture classrooms/memberships. **Do not auto-delete**. Require manual approval and dependency review (classroom ownership, memberships, any lecture artifacts).

## Storage (read-only)
- Buckets: avatars(public), receipts(private), branding(public), disputes-proof(private), uploads(public), sounds(public).
- Observed objects: `uploads/1de5bb28-85c4-4572-90d1-96040e9e7de3` (2 images; belongs to non-test user `1de5bb28...` not in auth sample? verify before action), `sounds/*` 11 files. No test-user avatar/profile objects enumerated in root listing; deeper per-user storage audit needed in Phase 3.

## Risks / Blockers Before Any Deletion
1. **Environment confirmation required** - confirm `urhcvdcpxhxmmnavkcvd` is the intended target (production/staging).
2. **Shared-object cleanup risk** - candidate users created community posts, study groups, group memberships, anonymous spectators, lecture classrooms/members. Deleting auth users may cascade or nullify; must map FK behavior per table before deletion.
3. **Admin-role test accounts** - 3 lecture e2e accounts have admin role; deleting without review is unsafe.
4. **Financial/audit integrity** - no candidate SC/payment rows found now, but recheck immediately before deletion; preserve ledger/history.
5. **Supabase Auth admin deletion** - irreversible via API; storage and some app rows may not rollback in same transaction. Need backup/recovery checkpoint.
6. **No automated cleanup executed** - existing scripts are domain-based and can be too broad for production without manifest approval.

## Recommended Next Phase (Phase 2/3 only after approval to proceed with planning)
- Build full FK/dependency graph from Postgres catalogs/openapi+SQL.
- Classify all 117 users with evidence; produce per-user manifest including non-test-domain unknowns.
- Generate dry-run SQL/admin operations for approved Category A only, excluding admin-role/financial/shared-owner edge cases.
- Identify archival/anonymization strategy for shared community/lecture records.
- Prepare backup/recovery checklist and explicit approval gate.

## No-Mutation Statement
No DB rows were inserted/updated/deleted/archived. No storage objects changed. No RLS/policies changed. No auth users changed. No destructive scripts run.
