# ExecPlan (Closed): WBS-3.2 — Catalogue & Template APIs Hardening

**Status:** Completed (ready for user review, commit, and PR)  
**Completed Date:** 2026-12-14  
**Branch:** `feat/wbs-3-2-catalogue-and-template-apis-hardening` (from `main` `d0a66d7`; local reference branch `feat/wbs-3-2-catalogue-and-template-apis` / `5e8a326` kept intact)

## 1. Goal & WBS / Issue Reference

- **WBS Activity**: `WBS-3.2` (Parent task `T-03`, Deliverables `D-02`, `D-08` in `docs/Project_Plan.md`) — *Catalogue and template APIs: exercises can be filtered by muscle group and templates retrieved; query tests pass against PostgreSQL.*
- **Requirements Covered**: `FR-05`, `FR-21`, `US-07`, `UC-03`, `NFR-01` (`docs/Requirements_Specification.md`); `FR-03`, `FR-13`, `FR-14`, `UC-07` incl. A1 Templates, `CON-04`, `NFR-01` (`origin/docs:docs/Requirements_Specification_Analysis.md`).
- **Objective**: Incrementally harden and complete `3.2-A` through `3.2-G` without breaking teammates' existing endpoints, DTOs, `FirebaseAdmin 3.7.1`, SQL `ExerciseDto` projections, Flutter consumer contracts, or passing tests.

## 2. Scope & Non-goals

### Files Changed (Strict WBS-3.2 Scope)
- `backend/GymTracker.Api/Endpoints/ProgramEndpoints.cs`
- `backend/GymTracker.Api/GymTracker.Api.csproj`
- `backend/GymTracker.Api.Tests/ProgramEndpointsTests.cs`
- `docs/API_Reference.md` (`## Catalogue and templates` section only)
- `docs/AI_Use_Log.md` (single `2026-12-14` row appended)
- `.agents/exec_plans/closed/wbs-3-2-catalogue-and-template-apis.md` (this archived ExecPlan)

### Preserved Untouched
- WBS-3.1 entities, `CatalogSeedData.cs`, `GymTrackerDbContext.cs`, EF Core migrations (0 schema changes).
- `FirebaseAdmin 3.7.1` and all other package references in `GymTracker.Api.csproj`.
- Direct SQL `.Select(e => new ExerciseDto(...))` projections in `ListExercisesAsync` and `GetExerciseByIdAsync`.
- WBS-3.3 program CRUD/versioning logic, `AuthorizationNegativeMatrixTests.cs`, mobile client files, `pubspec.lock`, and all post-Dec-10 documentation sections.

## 3. Architecture & Implemented Decisions

- **`3.2-A` (Defensive `\0` & `>64`-char bounds)**: `MaxCatalogueKeyLength = 64` aligns with `HasMaxLength(64)` in `GymTrackerDbContext.cs`. `ListExercisesAsync` short-circuits `muscleGroup.Contains('\0') || muscleGroup.Trim().Length > 64` before `ToLowerInvariant()` and also checks `normalized.Length > 64` post-lowercase (protecting against ICU expansion such as `64 × 'İ'`), returning `200 OK` `[]`. `TryNormalizeCatalogueKey` guards detail IDs before EF/PostgreSQL, returning `404 NotFound` `ApiErrorResponse`.
- **`3.2-B` (Turkish `tr-TR` locale safety)**: Extracted `internal static string? NormalizeMuscleGroupFilter(string? muscleGroup)` using `.Trim().ToLowerInvariant()`, exposed via `<InternalsVisibleTo Include="GymTracker.Api.Tests" />`, and `internal static IQueryable<Exercise> FilterExercisesByNormalizedMuscleGroup(...)` using `EF.Functions.Collate(e.PrimaryMuscleGroup, "C").ToLower() == normalized` so both client normalization and server-side PostgreSQL `lower(primary_muscle_group COLLATE "C")` stay immune to `tr-TR` dotless-`ı` even on non-default DB collations.
- **`3.2-C` (Additive detail-by-ID routes)**: Added `GET /api/exercises/{exerciseId}` (`GetExercise`) and `GET /api/program-templates/{templateId}` (`GetProgramTemplate`) under `/api` `.RequireAuthorization()`, trimming surrounding whitespace, enforcing exact-case PK match, and returning exact collection DTO shapes or `404` `ApiErrorResponse("Exercise not found.")` / `ApiErrorResponse("Program template not found.")`.
- **`3.2-D` & `3.2-E` (Auth negative matrix & PostgreSQL/unit coverage)**: Updated `ProgramEndpoints_RequireAuthentication` (all 4 catalogue/template routes + JSON content attached only on `POST`/`PUT`), added expired/wrong-project/invalid-issuer JWT `401` tests across all 4 routes, and added full PostgreSQL 17 & `tr-TR` unit/HTTP tests covering all 6 muscle groups, deterministic ordering, exact-match/wildcard/SQL-like/NUL/overlong/encoded-slash/ICU-expansion inputs, template hydration (`DisplayOrder 1..4`, `hanging-leg-raise` `TargetLoadKg == null`), and multi-user shared consistency.
- **`3.2-F` (OpenAPI & docs parity)**: Added `.Produces<ApiErrorResponse>(StatusCodes.Status401Unauthorized)` to all 4 routes alongside typed `200`/`404` `TypedResults`, verified `/openapi/v1.json` paths, `operationId`s, parameter `required` flags, and `application/json` response schemas, and updated `docs/API_Reference.md` and `docs/AI_Use_Log.md`.
- **`3.2-G` (Ordering & SQL projection)**: Added `.ThenBy(e => e.Id)` tie-breaking to `ListExercisesAsync` and `.ThenBy(e => e.ExerciseId, StringComparer.Ordinal)` to `ToProgramTemplateDto`, preserving direct SQL `.Select(e => new ExerciseDto(...))` projection on both exercise endpoints.

## 4. Verification Evidence

### Strict TDD RED Evidence (`tdd-test-author`, zero edits to `ProgramEndpoints.cs`)
- **RED Step 1 (PostgreSQL 17)**: `dotnet test --filter FullyQualifiedName~ProgramEndpointsTests` → **77 total, 46 passed, 31 failed**:
  - 26 failures from unmapped detail routes (`404` on `/api/exercises/{exerciseId}` and `/api/program-templates/{templateId}`),
  - 4 failures from unhandled `500 InternalServerError` (`Npgsql.PostgresException 22021: invalid byte sequence for encoding "UTF8": 0x00`) on NUL-byte filters,
  - 1 failure from missing OpenAPI `401` response and detail routes.
- **RED Step 2 (Compile RED)**: Added `<InternalsVisibleTo>` and `NormalizeMuscleGroupFilter_IsCultureInvariantUnderTurkishLocale` → `dotnet build` failed with 7 `CS0117` errors for missing `ProgramEndpoints.NormalizeMuscleGroupFilter`.

### Adversarial Audit Findings & Remediations (`adversarial-auditor`, read-only)
- **Result**: 0 Critical, 0 High, 3 Medium (`M-1`, `M-2`, `M-3`), 2 Low (`L-1`, `L-2`) — all 5 remediated:
  - `L-1`: Short-circuited `\0` and trimmed `>64`-char filters before calling `ToLowerInvariant()` while retaining post-lowercase length check (`64 × 'İ'` case).
  - `M-2`: Enabled and restored `factory.Server.PreserveExecutionContext = true` inside `ListExercises_UnderTurkishLocale_HandlesMuscleGroupFilter` so `tr-TR` flows into `TestServer`.
  - `M-3`: Added 64-char boundary, whitespace-padded 65-char, ICU `64 × 'İ'`, and `%2F` encoded-slash cases, and aligned invalid-ID test method names with actual inputs.
  - `L-2`: Strengthened `AssertOpenApiGetOperation` to check `application/json` response schemas on `200`/`401`/`404`, parameter `required` flags, and empty parameter list on `/api/program-templates`.
  - `M-1`: Updated `docs/AI_Use_Log.md` with final post-audit verification counts and audit outcome.

### Final CI Verification (`backend-ci-verifier`, isolated `postgres:17` on port `55432`)
- `dotnet restore GymTracker.slnx`: exit `0`
- `dotnet format whitespace GymTracker.slnx --verify-no-changes --no-restore`: exit `0`
- `dotnet build GymTracker.slnx --configuration Release --no-restore`: exit `0` (**0 warnings, 0 errors**)
- `dotnet test GymTracker.slnx --configuration Release --no-build`: exit `0` (**316/316 passed, 0 failed, 0 skipped**; **87/87** in `ProgramEndpointsTests`, including `FilterExercisesByNormalizedMuscleGroup_UsesPosixCCollationInGeneratedSql`)
- `dotnet tool restore`: exit `0` (`dotnet-ef 10.0.14`)
- `dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api --configuration Release --no-build`: exit `0` (`No changes have been made to the model since the last migration.`)
- Migration round-trip (`user_accounts` existence check): `database update` → `t`, `database update 0` → `f`, `database update` → `t`
- Disposable container cleanup verified (`docker rm -f` -> 0 remaining containers).

## 5. Outcome
All WBS-3.2 acceptance criteria (`3.2-A` through `3.2-G`) and CI gates are satisfied. Workstream closed and awaiting user confirmation before committing/pushing.
