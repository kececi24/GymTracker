# Current plan

Read [AGENTS.md](AGENTS.md) and [PLANS.md](PLANS.md) before starting or resuming substantial work.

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

## WBS-11.5 accessibility review and setup validation

ExecPlan: [wbs-11-5-accessibility-setup.md](exec_plans/active/wbs-11-5-accessibility-setup.md)

- Re-applied the WBS-11.5 delta (`71fc0a0..27f4f38`) onto `main` (`4868bbd`) with a 3-way merge; `main`'s newer layouts kept, AA colours/semantics ported (`GymColors.onAccent`, 48 dp targets, `Wrap` headers, period chips, `activeFill`).
- `mobile/pubspec.yaml` raised to `sdk: ^3.13.0` / `flutter: ^3.47.0` (matches `pubspec.lock` and CI); formatter style follows the declared language version, so `^3.12.0` broke CI's format gate.
- Verified: Dart 3.13.2 and CI's 3.13.7 both report 0 changed; `flutter analyze` clean; `flutter test` 119/119 pass; clean-copy `pub get --enforce-lockfile` and `flutter build apk --debug` succeed.
- Fixed the CI `flutter test` failure in `whole_product_integration_test.dart`: it answers the first-visit friend-request prompt, uses the current `workout-share-button` action (the old `Sharing` label is gone), continues past the sharing explanation, and scrolls the friends list before below-the-fold assertions.
- Fixed the CI `dotnet test` failure in `WholeProductIntegrationTests.ConnectAsync` (backend, 324/324 pass; `dotnet format` exit 0): incoming requests are opt-in since the privacy change, so the test enables `allowFriendRequests` for the recipient before sending a request; the old test expected a 200 from an account that had never answered the prompt.
- Next: review the diff with the user; commit/push only after explicit approval.
