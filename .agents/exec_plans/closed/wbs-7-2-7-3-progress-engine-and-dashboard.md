# WBS-7.2 / WBS-7.3 Progress Engine & Dashboard Hardening

**Status:** Completed (verified locally on branch `fix/wbs-7-2-7-3-progress-engine-and-dashboard`, branched from `main` `a9ba212`).

## 1. Goal & WBS / Issue reference

Harden and polish the **WBS-7.2 Progress engine** (`backend/GymTracker.Api`) and **WBS-7.3 History and progress dashboard UI** (`mobile/`), addressing approved audit items `7-A` through `7-N` on branch `fix/wbs-7-2-7-3-progress-engine-and-dashboard`.

Satisfies `docs/Project_Plan.md` activities **WBS-7.2** (deterministic server-side progress calculations across timezones, DST boundaries, edits, deletions, and future-dated workouts) and **WBS-7.3** (accessible, resilient, accurately rendered history and progress dashboard UI).

## 2. Scope & Non-goals

### Completed Scope
- **Backend (`backend/GymTracker.Api/Endpoints/ProgressEndpoints.cs`, `backend/GymTracker.Api.Tests/ProgressMetricFixturesTests.cs`)**:
  - `7-E`: DST-safe `ToUtcStart` (30-min/60-min midnight spring-forward advance + earliest UTC offset on ambiguous fall-back midnight) and `ResolveTimezone` with UTC fallback; consistent `PerformedAtUtc <= nowUtc` filtering across `/api/progress/muscles/current-week`, `/api/progress/body-map/current-week`, `/api/progress/home-summary`, and `/api/progress` (keeping future workouts in `history` per WBS-7.1).
  - `7-J`: Expanded `ProgressMetricFixturesTests.cs` with 6-group `Muscles` assertions at every fixture stage, invalid-timezone UTC fallback test, future-workout exclusion across current-week & home-summary endpoints, and `ProgressTimezoneUnitTests` (30-min/60-min spring-forward + ambiguous midnight fall-back).
  - `7-M` (backend): Culture-safe `StringComparison.OrdinalIgnoreCase` in `GetCurrentWeekMusclesAsync`.
- **Mobile (`mobile/lib/`, `mobile/test/`)**:
  - `7-A`: `_EditSetDialog` strict validation via `validateWorkoutSetInput` (`1 <= reps <= 500` base-10, optional finite `0 <= load <= 1000` with max 2 decimals), inline `errorText` keeping dialog open, `scrollable: true`, controller disposal.
  - `7-B`: Async lifecycle safety (`_actionInFlight`, `SAVE CHANGES` `try/catch/finally` with `saving` state + inline sheet error + `PopScope(canPop: !saving)` + in-flight save tracking + fallback error banner, `mounted`/`sheetContext.mounted` guards, `_retryPending` `mounted` guard).
  - `7-C`: Preserved relative percentage representation in muscle legend (`${item.value.round()}%` relative to max set count, avoiding unformatted float overflow like `33.33333333333333%`), `VOLUME` radar center label, and `showSummary: false` on expanded `MuscleMapScreen` per Product Owner preference, while keeping responsive `Wrap` layout, `periodLabel`, and error `onRetry`.
  - `7-D`: Inline `Key('workout-detail-notice')` banner inside `_WorkoutDetail`; clearing stale notice on open/close/refresh/new actions while preserving post-edit offline sync notice until reconnect.
  - `7-F`: Exact decimal and signed delta formatting (`formatProgressDecimal`, `formatSignedProgressDelta`, `formatSetLoad`).
  - `7-G`: Extracted `WeeklyTrendPainter`, `DetailChartPainter` (no non-uniform `canvas.scale`, Y-axis ticks added), and `MiniChartPainter` (full-width 4-week span) with slot-centered X coordinates, dynamic left gutter, deduplicated ticks, and strided collision-free X labels.
  - `7-H`: WCAG 2.1 AA contrast (`>= 4.5:1` across dark/light tokens including `light.peach` `0xFFB84810` and dark active switch `0xFFC93000`), `>= 48dp` targets, 200% text scaling without overflow, and chart/control `Semantics`.
  - `7-I`: Parsed `bodyweightRepetitions` in `ProgressWeek` and added conditional `_BodyweightSummaryCard`.
  - `7-K`: Isolated `sync()` and `pending()` into independent `try/catch` blocks.
  - `7-L`: `'Bodyweight'` (replacing `'BW kg'`), singular/plural `set`/`sets`, human-readable exercise names.
  - `7-M` (mobile): Replaced dead `GOAL` tile with period `BEST`; wired `MuscleMapScreen` `onRetry` (only when `!_loading && _error != null`) and `_loadedWeeks ?? _selectedWeeks` `periodLabel`.
  - `7-N`: Added `progress_formatters_test.dart` (18 unit tests), 17 new widget/accessibility/audit regression tests in `progress_screen_test.dart`, and updated `workout_sync_service_test.dart` copy assertions.
- **Docs**: Updated `docs/API_Reference.md` and `docs/AI_Use_Log.md`.

### Deferred / Non-goals
- **`7-O` (Offline progress cache) — DEFERRED (No-Go)**: `WorkoutDatabase` (`schemaVersion => 1`, no migration strategy) serves both Android SQLite and Flutter Web (`sqlite3.wasm`/`drift_worker.js` from PR #73); deferring avoids schema-migration churn inside this fix PR while `7-K` keeps locally queued offline workouts visible.
- No EF Core schema changes, no `pubspec.yaml`/`pubspec.lock` changes, no unrelated screen modifications.

## 3. Adversarial Audit Findings & Resolutions

An independent read-only adversarial auditor reviewed the full diff and identified 7 concrete edge cases (0 Critical, 1 High, 2 Medium, 4 Low), all fixed and regression-tested:
1. **(High)** Guarded `_editWorkout` modal dismissal during `saving == true` with `PopScope(canPop: !saving)`, tracked in-flight save in `finally` before resetting `_actionInFlight`, and added fallback `_historyNotice` on error if sheet unmounted.
2. **(Medium)** Restricted `MuscleMapScreen` `onRetry` to `(!_loading && _error != null)` so `Retry` does not render while loading.
3. **(Medium)** Darkened `GymColors.light.peach` from `0xFFC24F14` (`4.29:1`) to `0xFFB84810` (`4.78:1` on background, `5.29:1` on card).
4. **(Low)** Passed `radix: 10` to `int.tryParse` in `validateWorkoutSetInput` so `'0x10'` hex strings are rejected.
5. **(Low)** Added `Key('edit-workout-empty-hint')` guidance when all sets are removed in `_editWorkout`.
6. **(Low)** Cleared `_historyNotice` when selecting another workout from History.
7. **(Low)** Clamped leftmost X-axis label `dx` lower bound to `math.min(chart.left, maxDx)` in `progress_charts.dart` to prevent Y-axis `'0'` overlap at 200% scale.

## 4. Verification Evidence

- **Backend (against PostgreSQL 17 Docker container, cleaned up afterward)**:
  - `dotnet format whitespace GymTracker.slnx --verify-no-changes` -> **PASS (exit 0)**
  - `dotnet build GymTracker.slnx --configuration Release` -> **PASS (0 warnings, 0 errors)**
  - `dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api` -> **PASS (`No changes have been made to the model since the last migration.`)**
  - `dotnet test GymTracker.slnx --configuration Release --no-build` -> **PASS (247/247 passed, 0 failed, 0 skipped)**
- **Mobile (`Flutter 3.47.9` / `Dart 3.13.7`)**:
  - `flutter pub get --enforce-lockfile` -> **PASS (exit 0)**
  - `dart format --output=none --set-exit-if-changed` (all 18 touched/new lib & test files) -> **PASS (0 changed)** *(Note: untouched pre-existing `mobile/lib/features/goals_preferences/goals_preferences_screen.dart` from `main` `a9ba212` has pre-existing Dart 3.13 formatting drift outside this PR's scope.)*
  - `flutter analyze` -> **PASS (0 issues)**
  - `flutter test` -> **PASS (96/96 passed, 0 failed)**
