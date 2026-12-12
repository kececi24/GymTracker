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

## WBS-11.5 accessibility review and setup validation

ExecPlan: [wbs-11-5-accessibility-setup.md](exec_plans/active/wbs-11-5-accessibility-setup.md)

- Added `mobile/test/accessibility_test.dart` (8 tests): WCAG contrast, 2x text scaling with rich data, semantics labels, 48 dp targets.
- Fixed palette (dark muted, light accent/electric/green/amber/peach/purple, radar labels) and added `GymColors.onAccent` for accent-filled controls.
- Fixed 2x overflows and 34–46 dp controls across nav, home, progress, workout, plan, profile, coach, library, transformation.
- Local verification: format 0 changed, analyze clean, `flutter test` 62/62.
- Clean-copy mobile setup reproduced: pub get --enforce-lockfile, format, analyze, 62/62 tests, debug APK built.
- Backend clean-copy Compose validation passed on retry (health + OpenAPI ok, `down -v` clean); evidence recorded in `docs/evidence/WBS-11.5-accessibility-setup.md`.
- Next: review uncommitted diff; move WBS-11.5 plan to closed after approval.
