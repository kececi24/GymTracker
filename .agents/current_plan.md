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
