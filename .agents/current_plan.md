# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

## WBS-16.2 public workout-plan sharing UI

ExecPlan: [wbs-16-2-public-plan-sharing.md](exec_plans/active/wbs-16-2-public-plan-sharing.md)

- Implemented publish, update, unpublish, browse, preview, and retry-safe import in the Workout Library (issue #112). After review, publishing sends the previewed version and asks for community terms, and pending import keys survive a restart.
- Verified: `dart format` 0 changed, `flutter analyze` clean, `flutter test` 265/265 passed, `dotnet test` 415/415 passed. No emulator or live API run yet.
- Next: PR review from `feat/wbs-16-2-public-plan-sharing`, then a two-account emulator run against a live API.

## Four-purpose AI Coach

ExecPlan: [four-purpose-ai-coach.md](exec_plans/active/four-purpose-ai-coach.md)

- Implemented end-to-end across backend (`20261217211057_AddFourPurposeCoachAndCustomExercises`, purpose-aware conversations, per-purpose permissions, owner-scoped custom exercises, `/api/coach/logging-draft`, extended `/api/ai/program-proposal`), Flutter (`mobile/lib/features/coach/`, 2×2 hub, `CoachAvatar`, `GymColors` yellow/red tokens, draft review & confirmation card), tests, and docs (`API_Reference.md`, `Project_Plan.md`, `Requirements_Specification.md`, `AI_Use_Log.md`).
- Verified: `dotnet format` exit 0, `dotnet test` 337/337 passed against PostgreSQL 17, EF `has-pending-model-changes` clean + `update` → `0` → `update` exit 0, Compose `/health` + `/openapi/v1.json` (67 paths) passed, `flutter pub get --enforce-lockfile`, `dart format` 0 changed, `flutter analyze` 0 issues, `flutter test` 173/173 passed.
- Next: review uncommitted diff with user; Git remains read-only until explicit commit/PR approval.

## WBS-8.5 goal, program, and insight UI

ExecPlan: [wbs-8-5-goal-program-insight-ui.md](exec_plans/active/wbs-8-5-goal-program-insight-ui.md)

- Working directly on `main` per user request; changes remain uncommitted until approval.
- Program review already exists; added the missing AI goal suggestion and progress insight review flows.
- Shared review sheet handles loading, cancel, retry, failure, and manual fallback.
- `dart format` 0 changed, `flutter analyze` clean, `flutter test` 53/53 passed.
- Next: review the uncommitted diff with the user; commit/push only after explicit approval.

## WBS-10.3 release packaging

ExecPlan: [wbs-10-3-release-packaging.md](exec_plans/active/wbs-10-3-release-packaging.md)

- `scripts/release/package-release.ps1` (clean-checkout Firebase placeholder ordering + conditional `key.properties` check) and `mobile/android/app/build.gradle.kts` (AGP `debug` signing fallback) are fixed and verified.
- Commit `00e3510` tagged `v0.1.0-rc.1`; package built with all six checks passing, byte-reproducible source archive (`373` entries, `0` leaks), and verified Compose startup from the extracted archive (`/health` OK, `/openapi/v1.json` 200).
- Evidence: [WBS-10.3-release-packaging.md](../docs/evidence/WBS-10.3-release-packaging.md).
- Next: provide release keystore, complete Release Checklist sign-off, and cut the final accepted tag after WBS-11.10/12.5.

## WBS-11.4 whole-product integration

ExecPlan: [wbs-11-4-whole-product-integration.md](exec_plans/active/wbs-11-4-whole-product-integration.md)

- `WholeProductIntegrationTests` (backend) and `whole_product_integration_test.dart` (Flutter cross-screen) both pass; two `plan_page.dart` layout overflows fixed.
- Live 10/10 signed-in screen walkthrough PASSED on the `Medium_Phone` Android 16 emulator with real Firebase Auth (`gymtracker-dd0d6`) and Docker Compose PostgreSQL (`artifacts/wbs-11.4/step2-plan.png`..`step10-isolation.png`).
- Recorded one low-severity debug-mode controller-disposal defect (`workout_screen.dart`) for WBS-11.9.
- Next: optional physical-phone confirmation before final release sign-off.

## WBS-11.7 performance and release candidate

ExecPlan: [wbs-11-7-performance-release-candidate.md](exec_plans/active/wbs-11-7-performance-release-candidate.md)

- Seed/load harness run PASS (100 users, 10,000 sets, 10 users, 5 minutes, overall p95 11 ms, heaviest `home-summary` 17 ms, 0 errors); read-only GET mix documented in Limitations.
- Rebuilt release APK clean-install/cold launch PASS on emulator (`TotalTime` 1,646 ms, 0 fatals); warm resume 12–13 ms; warmed tab switches < 100 ms net (live API 0.85–2.21 ms); final Trivy scans PASS (0 findings).
- Evidence: [WBS-11.7-performance-release-candidate.md](../docs/evidence/WBS-11.7-performance-release-candidate.md).
- Next: optional physical-phone timing confirmation before final release sign-off.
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


## WBS-11.9 final defect fixes and regression

ExecPlan: [wbs-11-9-final-defect-fixes.md](exec_plans/active/wbs-11-9-final-defect-fixes.md)

- Base: rebased onto `main` (`aa1e026`) after WBS-11.5 was merged as PR #83; the earlier stack on `feat/WBS-11.5` was dropped.
- Recorded `'_dependents.isEmpty'` crash no longer reproduces: controllers are owned by `State` since `56fa528`; owner audit of `mobile/lib` shows no caller-dispose pattern left.
- Added keyboard-visible regression cases (set editor, rename dialog, program editor via barrier dismiss) to `workout_logging_disposal_test.dart`.
- Verified on the rebased base: `dart format` 0 changed, `flutter analyze` clean, disposal suite 5/5, full mobile suite 129/129.
- Blockers: no running emulator/phone for a live IME pass and no .NET SDK on this host, so backend regression stays with CI.
- Pushed as `5217de5` on `feat/WBS-11.9` (force-with-lease; the pre-rebase stack `04018a5` was replaced) and rebased onto `main`, so the PR merges without conflicts.
- Next: open the WBS-11.9 PR against `main`; then move the ExecPlan to `exec_plans/closed/` after merge.

## WBS-15.2 joint-workout UI and reminders

ExecPlan: [wbs-15-2-joint-workout-ui.md](exec_plans/active/wbs-15-2-joint-workout-ui.md)

- Implemented invite, status, accept/decline, and cancel-for-everyone in Plan, and per-invitee reminders in the backend (issue #111). After review, only one API instance dispatches reminders at a time, and cancelling warns when invitations could not be checked.
- Verified: 422 backend tests, migration rollback/re-apply, 264 Flutter tests, formatting and analysis clean. No live FCM or emulator run yet.
- Next: PR review from `feat/wbs-15-2-joint-workout-ui`, then a two-account run on devices with live FCM.
