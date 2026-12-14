# WBS-11.3 security and AI hardening

## Goal & WBS / Issue reference

Prove that adversarial AI inputs and ownership/friendship authorization are enforced across the integrated API, and fix any endpoint that fails.

- WBS activity: `WBS-11.3` in `docs/Project_Plan.md`
- GitHub issue: #43
- Prerequisites now in `main` at `b04f021`: WBS-8.4 (AI planning), WBS-9.1 (friends and private sharing), WBS-11.1 (scan gates)

## Scope & Non-goals

In scope:

- `backend/GymTracker.Api.Tests/` — a negative authorization matrix over every owner-scoped and friendship-scoped route, plus adversarial AI input tests.
- Product fixes only where a test exposes a real authorization or AI-safety defect.
- `docs/evidence/WBS-11.3-security-ai-hardening.md` — recorded outcomes.
- `docs/API_Reference.md` — only if a contract changes.

Non-goals:

- No new features, schema changes, or client work.
- WBS-11.4 whole-product integration, WBS-11.6 regression evidence, and WBS-11.7 performance remain separate.

## Architecture & Key Decisions

- Reuse `PostgresApiFactory` / `PostgresApiCollection` and `CreateAuthenticatedClient` as the WBS-11.1 harness.
- Table-driven tests have one row per (method, path) so a new route missing authorization fails visibly.
- Ownership expectations follow `docs/API_Reference.md`: `403` when a foreign resource exists, `404` when it does not or must not be revealed, `401` when unauthenticated.
- AI adversarial cases assert three invariants: proposals are never persisted, provider output is schema-validated, and prompts contain only the caller's data.

## Discoveries & Blockers

- Preflight 2026-12-10: .NET SDK 10.0.302 available; Docker Desktop started (server 28.4.0); disposable PostgreSQL 17 on `127.0.0.1:5432` for the test run.
- Friend/share negative cases already exist in `FriendSharingEndpointsTests`; the new suite extends rather than duplicates them.
- Gap analysis over every registered route found missing `401` assertions on catalogue, scheduling list, onboarding, progress, coach and reminder routes, plus missing cross-account checks for coach conversations, photos, archived programs, foreign scheduled-session links and foreign program versions.
- Two defects surfaced: scheduling merged unknown and foreign program versions into `400`; the AI parser accepted numeric strings because `JsonSerializerDefaults.Web` enables `AllowReadingFromString`. Both are fixed.
- Audited and kept deliberately: foreign coach conversations return `404` to avoid disclosure; device registration may reassign the same physical `deviceId` on account switch, while deletion stays owner-scoped.

## Validation Plan & Evidence

```powershell
dotnet format whitespace GymTracker.slnx --verify-no-changes
dotnet test GymTracker.slnx
```

Result 2026-12-10: formatting exit 0; 233/233 backend tests passed (22 new authorization, 11 new AI).
Evidence: [docs/evidence/WBS-11.3-security-ai-hardening.md](../../../docs/evidence/WBS-11.3-security-ai-hardening.md).

## Remaining Work

- [x] Map routes and existing negative coverage; record gaps.
- [x] Add the authorization matrix and adversarial AI tests.
- [x] Fix any failing endpoint.
- [x] Run the full backend suite and formatting check.
- [x] Write evidence and update plan state; commit only after approval.
- [x] Review the diff, then commit and push `4e0eb58` to `origin/feat/wbs-11-3-security-ai-hardening`.
- [x] Remove the disposable PostgreSQL container after the campaign.
- [ ] Open a PR closing #43 if the user requests it.
