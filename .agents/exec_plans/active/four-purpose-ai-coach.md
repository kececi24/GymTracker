# Four-purpose AI Coach

## 1. Goal & WBS / Issue reference

Replace the direct single-chat AI Coach entry with a responsive **2×2 Four-Purpose AI Coach hub** backed by the existing ASP.NET Core API gateway and Gemini adapter:

- **Upper left (`logging`, Yellow):** Log workouts — turn past/daily workout notes into an editable structured log with date selection, clarification questions, candidate exercise matching, and inline custom-exercise confirmation.
- **Upper right (`insights`, Orange):** Training insights — discuss history, progress, goals, and consistency grounded in computed progress metrics (and honestly note insufficient history).
- **Lower left (`nutrition`, Purple):** Nutrition coach — discuss what and when to eat with advice staying strictly in chat (no food diary or meal-plan persistence).
- **Lower right (`program_creation`, Red):** Create a program — gather user preferences in chat and generate an unpersisted program proposal opened in the existing editable program form.

Expands `T-08` (`WBS-8.2`–`WBS-8.5`) and `T-03` (`WBS-3.1`–`WBS-3.2` owner-scoped custom exercises) in `docs/Project_Plan.md` and `FR-14`–`FR-18` in `docs/Requirements_Specification.md`.

## 2. Scope & Non-goals

**In scope:**
- `backend/GymTracker.Api/`:
  - Purpose-aware `CoachConversation` (`logging`, `insights`, `nutrition`, `program_creation`, `legacy`) with partial unique `(owner_uid, purpose)` constraint for active purposes and EF Core migration.
  - Per-purpose `CoachPurposePermission` table (`granted`, `declined`, `revoked`; unset when absent), `GET/PUT/DELETE /api/coach/permissions`, and gateway context enforcement.
  - Owner-scoped custom exercises (`exercises.owner_uid` nullable FK, `GET/POST /api/exercises/custom`, explicit confirmation + canonical `ExerciseTargets` validation) with owner isolation across catalogue queries, workout validation, program validation, program sharing publication, progress aggregation, AI progress insight, and `AccountDeletionService`.
  - Purpose-specific server-side instructions & context assembly in `CoachEndpoints`, typed errors (`ProviderUnavailable`/`NotConfigured` 503, `Timeout` 504, `QuotaExhausted`/`Disabled` 429, `MalformedOutput`/`SchemaValidationFailed` 422, `MissingPermission` 403, `PurposeMismatch`/`InputTooLarge` 400).
  - Rich `POST /api/coach/logging-draft` route (preserving `/api/ai/workout-draft-preview` backward compatibility).
  - Extended `POST /api/ai/program-proposal` accepting optional user instructions/conversation while preserving no-body callers.
- `backend/GymTracker.Api.Tests/`: comprehensive tests for migrations/schema, legacy chats, owner isolation, custom exercises, account deletion, per-purpose gateway behavior, permissions, logging drafts, program proposals, errors, quota, and 30s cancellation.
- `mobile/lib/`:
  - `GymColors` yellow & red theme tokens (WCAG AA checked in light & dark themes).
  - Dedicated `mobile/lib/features/coach/` (`data`, `application`, `presentation/screens`, `presentation/widgets`) with shared `CoachAvatar`, `CoachHubScreen`, `CoachChatScreen`, `CoachDraftReviewScreen`, `LegacyCoachChatsScreen`, permission banner/dialog, exercise confirmation card, and owner-scoped local conversation-link cache reconciled against server on launch.
  - Rewire both AI Coach entries in `workout_screen.dart` (`workout-hub-coach` and `workout-coach-launcher`) to `CoachHubScreen`.
- `mobile/test/`: unit/widget/e2e tests for hub, routes, independent histories, local-link recovery, permissions, logging draft + custom exercise + approve/edit/discard, insights, nutrition, program creation, narrow screens, keyboard, large text, and light/dark themes.
- `docs/`: update `docs/API_Reference.md`, `docs/Project_Plan.md`, `docs/Requirements_Specification.md`, and `docs/AI_Use_Log.md`.

**Non-goals:**
- No food diary, macro tracker, or persisted meal-plan database model.
- No second AI gateway service; no provider API key in Flutter.
- No auto-persistence of AI workout logs, custom exercises, or programs without explicit user confirmation.
- No mutating Git operations without explicit user authorization.

## 3. Architecture & Key Decisions

- **Conversation purposes**: `CoachPurposes` defines active values `logging`, `insights`, `nutrition`, `program_creation` plus `legacy`. Existing rows migrate to `legacy`. Partial unique index `ux_coach_conversations_owner_active_purpose` enforces one thread per `(owner_uid, purpose)` where `purpose <> 'legacy'`. `POST /api/coach/conversations` with no body preserves legacy creation (`201`); with an active `purpose` returns the unique thread idempotently (`201` on create, `200` on existing).
- **Per-purpose permissions**: `coach_purpose_permissions` stores `(owner_uid, purpose, status, updated_at_utc)`. Before assembling goals/history/metrics context in the gateway, check `status == "granted"`. If declined/revoked/unset, chat stays usable with limited context (`limitedContext: true`) and never queries/injects user history or goals; endpoints/requests with `requireDataAccess: true` return `403 MissingPermission`.
- **Owner-scoped custom exercises**: Nullable `owner_uid` on `exercises` (`ON DELETE RESTRICT` FK to `user_accounts`, deleted in `AccountDeletionService` after `workout_sets` and `program_version_exercises`). ID format `custom-<8hex>-<slug>` (<=64 chars). Publishing a program containing a custom exercise is rejected with `400` to guarantee cross-user isolation.
- **Logging draft flow**: `POST /api/coach/logging-draft` matches against all selectable reviewed exercises + caller's custom exercises, enforces server-side load/unit checks (never silently inventing loads/units/identities), populates `candidateMatches`, requires known canonical muscle target before offering custom-exercise confirmation, and returns `status: "ready" | "needs_clarification"`. Approve saves via existing `WorkoutRepository.finish` (`POST /api/workouts` + idempotent UUID `operationId`).
- **Local conversation links**: File-based owner-scoped JSON store (`CoachConversationLinkStore`, same pattern as `OnboardingDraftStore`) storing `{ownerUid -> {purpose -> conversationId}}`, always reconciled with `GET /api/coach/conversations` on open/launch so reinstalls recover seamlessly.

## 4. Discoveries & Blockers

- **Preflight passed**: `.NET 10.0.201`, `dotnet-ef 10.0.14`, `Flutter 3.47.9`, `Dart 3.13.7`, `Docker 29.9.2`.
- **Sandbox constraints**: `docker` and `flutter`/`dart` commands require `BypassSandbox: true` on this Windows host; `dotnet` runs inside sandbox except when connecting to Dockerized PostgreSQL.
- **Existing guardrails**:
  - `mobile/test/accessibility_test.dart` freezes `dark.accent`, `dark.muted`, `light.accent`, `light.muted` and enforces >=4.5:1 WCAG AA contrast on `GymColors` tokens.
  - `mobile/test/branding_test.dart` references `CoachChatScreen` — keep compatibility export/wrapper or update imports cleanly.
  - `mobile/lib/core/api/api_client.dart` sets global `receiveTimeout: 5s` — AI calls must pass per-request `Options(receiveTimeout: Duration(seconds: 35))` so 30s server timeouts are not cut off early by Dio!

## 5. Validation Plan & Evidence

- **Backend**:
  - `dotnet format whitespace GymTracker.slnx --verify-no-changes --no-restore` — **PASS** (exit 0)
  - `powershell -ExecutionPolicy Bypass -File scripts/local-dev/test-backend.ps1` (disposable PostgreSQL 17) — **PASS** (`337/337` xUnit tests passed, including new `FourPurposeCoachTests`, updated `CoachEndpointsTests`, and updated `AccountDeletionTests`)
  - `dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api --no-build` — **PASS** (0 pending changes)
  - Migration round-trip (`database update` -> `database update 0` -> `database update`) against PostgreSQL 17 — **PASS** (exit 0)
- **Mobile (`mobile/`)**:
  - `flutter pub get --enforce-lockfile` — **PASS**
  - `dart format --output=none --set-exit-if-changed lib test` — **PASS** (141 files, 0 changed)
  - `flutter analyze` — **PASS** (0 issues)
  - `flutter test` — **PASS** (`173/173` tests passed, including `four_purpose_coach_test.dart` and expanded WCAG AA contrast checks in `accessibility_test.dart`)
- **Compose smoke check**:
  - `docker compose -p gymtracker-smoke -f compose.yaml up -d` (built `gymtracker-api:local` in Release) -> `/health` `{"status":"ok"}`, `/openapi/v1.json` (`67` paths, confirmed `/api/coach/logging-draft`, `/api/coach/permissions`, `/api/exercises/custom`), clean `down -v` — **PASS**

## 6. Remaining Work

- [x] Backend models (`CoachConversation.Purpose`, `CoachPurposePermission`, `Exercise.OwnerUid`), `GymTrackerDbContext`, EF migration, and `AccountDeletionService` updates.
- [x] Backend custom-exercise endpoints & owner-isolation updates (`ProgramEndpoints`, `WorkoutEndpoints`, `ProgramSharingEndpoints`, `ProgressEndpoints`, `AiPlanningEndpoints`).
- [x] Backend 4-purpose `CoachEndpoints`, permissions endpoints, `POST /api/coach/logging-draft`, and extended `POST /api/ai/program-proposal`.
- [x] Backend test suites covering all requirements.
- [x] Mobile `GymColors` tokens, `mobile/lib/features/coach/` implementation, and `workout_screen.dart` rewiring.
- [x] Mobile widget & end-to-end tests.
- [x] Full verification suite (backend, migrations, mobile, compose) and docs (`API_Reference.md`, `Project_Plan.md`, `Requirements_Specification.md`, `AI_Use_Log.md`).
- [ ] User review of uncommitted diff; Git remains read-only until explicit commit/PR approval.
