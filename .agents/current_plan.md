# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-11.3 security and AI hardening

ExecPlan: [wbs-11-3-security-ai-hardening.md](exec_plans/active/wbs-11-3-security-ai-hardening.md)

- Branch `feat/wbs-11-3-security-ai-hardening` from `main` `b04f021`.
- Added `AuthorizationNegativeMatrixTests` (22 cases) and `AdversarialAiInputTests` (11 cases); fixed scheduling ownership statuses and strict AI number parsing.
- `dotnet test GymTracker.slnx`: 233/233 passed; formatting check exit 0.
- Evidence: `docs/evidence/WBS-11.3-security-ai-hardening.md`.
- Next: review the diff with the user, then commit/push/open a PR closing #43 only after explicit approval. Remove the disposable PostgreSQL container afterwards.

## WBS-8.5 goal, program, and insight UI

ExecPlan: [wbs-8-5-goal-program-insight-ui.md](exec_plans/active/wbs-8-5-goal-program-insight-ui.md)

- Working directly on `main` per user request; changes remain uncommitted until approval.
- Program review already exists; added the missing AI goal suggestion and progress insight review flows.
- Shared review sheet handles loading, cancel, retry, failure, and manual fallback.
- `dart format` 0 changed, `flutter analyze` clean, `flutter test` 53/53 passed.
- Next: review the uncommitted diff with the user; commit/push only after explicit approval.

## Account deletion and legal deletion audit logs

ExecPlan: [account-deletion-and-audit-logs.md](exec_plans/active/account-deletion-and-audit-logs.md)

- Implemented backend-driven `DELETE /api/users/{uid}`, Firebase Admin revocation/deletion + reconciliation queue, 17-table ordered erasure (`ON DELETE RESTRICT` preserved, `auth_email_rate_limits` untouched), zero-PII 3-year hash-chained `account_deletion_audit_logs`, zombie-account tombstones, and `X-Compliance-Api-Key` developer compliance API.
- Implemented Flutter `DELETE ACCOUNT` card below `SIGN OUT` in `ProfilePage`, password-only confirmation sheet (Google fallback for Google-only accounts), full local teardown, and legal receipt ID dialog.
- Verified: `dotnet test` 251/251 passed, `dotnet format` exit 0, EF migration rollback/re-upgrade exit 0, `dart format` 0 changed, `flutter analyze` clean, `account_deletion_test.dart` 2/2 passed.
- Next: plug in the user's live Privacy Policy URL when provided; review diff before any Git commit.

## Move privacy choices out of onboarding

ExecPlan: [move-privacy-out-of-onboarding.md](exec_plans/active/move-privacy-out-of-onboarding.md)

- Implemented end-to-end across backend (`20261214153038_MovePrivacyToPointOfUse` migration, endpoints, raw SQL), mobile (8-step onboarding, deleted `privacy_access_scene.dart`, point-of-use `FriendsScreen` & `WorkoutSharingDialog`, offline `Sync to share`), tests, and docs.
- Verified: `dotnet format` exit 0, `dotnet test` 254/254 passed, EF migration upgrade/data-preservation/rollback/re-upgrade passed, `dart format` 0 changed, `flutter analyze` clean, `flutter test` 109/109 passed (including fixed `home_tab_test.dart` date-format expectations and Home date-rollover hardening).
- Next: review uncommitted diff with user (unrelated `gym_story_step.dart` edits preserved untouched); Git remains read-only until commit approval.
