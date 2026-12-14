# WBS-3.1: Domain Data Model and Reviewed Catalogue Evidence

**WBS activity:** WBS-3.1 — Domain data model and catalogue seed (`T-03`, `D-02`, `D-08`)  
**Requirements covered:** `FR-05`, `FR-06`, `US-06` ([Requirements Specification](../Requirements_Specification.md)); `FR-13`, `FR-14`, `FR-15`, `FR-16` (`origin/docs:docs/Requirements_Specification_Analysis.md`)  
**Verified revision:** `a9ba2126e2a8c5d6ad60fab801928c378e8a3adc` (`main`)  
**Review date:** 2026-12-14  
**Status:** Technical implementation complete; awaiting second-member PR approval for two-member catalogue sign-off

---

## 1. Purpose and Traceability

This document records the verification of GymTracker's core domain schema, normalization rules, EF Core migration history, and seeded exercise/template catalogue against the WBS-3.1 acceptance criteria in the [Project Plan](../Project_Plan.md) and the *Reviewed catalogue* definition in the Requirement Analysis Report (*"two members have checked each entry's name, muscle, category, and equipment"*).

**Authoritative source artifacts inspected:**

- [GymTrackerDbContext.cs](../../backend/GymTracker.Api/Data/GymTrackerDbContext.cs) — entity models, column types, precision, foreign keys, unique indexes, and `HasData` seed bindings.
- [CatalogSeedData.cs](../../backend/GymTracker.Api/Data/CatalogSeedData.cs) — 20 exercises, 3 predefined program templates, and 12 ordered template prescriptions.
- [WorkoutRecord.cs](../../backend/GymTracker.Api/Data/WorkoutRecord.cs) — workout-to-program-version foreign keys and kilogram/repetition database check constraints.
- [20261108122301_IdentityCatalogueAndPrograms.cs](../../backend/GymTracker.Api/Data/Migrations/20261108122301_IdentityCatalogueAndPrograms.cs) — migration creating the catalogue, template, and versioned program tables, seeding initial data, and defining reversible `DropTable` rollbacks.
- [ProgramEndpointsTests.cs](../../backend/GymTracker.Api.Tests/ProgramEndpointsTests.cs) — PostgreSQL integration tests covering seeded catalogue/template reads and immutable program-version snapshots.

---

## 2. Domain Data Model Verification

Every data-model requirement from [Project Plan §1.5](../Project_Plan.md) and `WBS-3.1` is implemented and migrated in PostgreSQL 17:

| Domain concern | Tables & columns | Enforced invariants | Result |
| --- | --- | --- | --- |
| **Account ownership** | `user_accounts(firebase_uid PK)`, `training_programs(owner_uid)`, `workout_records(owner_uid)`, `user_goals(owner_uid)`, `scheduled_sessions(owner_uid)` | `owner_uid` (`varchar(128)`, `NOT NULL`) references `user_accounts.firebase_uid` (`ON DELETE CASCADE`) with dedicated owner indexes. Server derives identity strictly from verified Firebase tokens. | PASS |
| **Units & timestamps** | `height_cm` / `weight_kg` (`numeric(5,2)`), `target_load_kg` / `load_kg` (`numeric(6,2)`), `rest_seconds` (`integer`), `*_at_utc` (`timestamp with time zone`), `display_timezone` (`varchar(64)`, default `'UTC'`) | External loads are stored exclusively in kilograms (`load_kg IS NULL OR load_kg BETWEEN 0 AND 1000` and `repetitions BETWEEN 1 AND 500` enforced by check constraints on `workout_sets`); `NULL` load represents bodyweight/unloaded sets. All timestamps are stored in UTC alongside the user's display timezone. | PASS |
| **Exercise catalogue** | `exercises(id PK, name, primary_muscle_group, category, default_equipment, description)` | Indexed on `primary_muscle_group`; referenced by `program_template_exercises`, `program_version_exercises`, and `workout_sets` with `ON DELETE RESTRICT` to prevent orphaned history. | PASS |
| **Predefined templates** | `program_templates(id PK, name, description, recommended_experience_level)`, `program_template_exercises(id PK, template_id, exercise_id, display_order, target_sets, target_reps, target_load_kg, rest_seconds)` | Unique index on `(template_id, display_order)`; `template_id` cascades on template delete; `exercise_id` restricted. | PASS |
| **Immutable program versions** | `training_programs(id PK, owner_uid, source_template_id, current_version_number, current_version_id, is_archived)`, `program_versions(id PK, program_id, version_number, name, description, created_at_utc)`, `program_version_exercises(...)` | Unique `(program_id, version_number)` and `(program_version_id, display_order)`. Archiving sets `is_archived = true` while retaining all snapshots. `workout_records.program_version_id` references `program_versions.id` with `ON DELETE RESTRICT`, preserving historical snapshots across edits and archival. | PASS |
| **Migration hygiene** | 13 versioned EF Core migrations starting from `InitialAccounts` through `AddAuthEmailRateLimits` | Zero pending EF Core model changes (`dotnet ef migrations has-pending-model-changes`). Full upgrade → rollback to `0` → re-apply is verified by the `backend` CI job on every push and PR. | PASS |

> **Scope note on non-blocking hardening:** `workout_sets` enforces repetition and load bounds at the database level via PostgreSQL `CHECK` constraints, whereas `program_template_exercises` and `program_version_exercises` enforce set/rep/load/rest ranges at the API validation boundary (`ProgramEndpoints.cs`). No defect exists on valid API writes; database-level `CHECK` constraints on program prescription tables remain an optional defense-in-depth improvement.

---

## 3. Reviewed Exercise Catalogue (20 / 20 Seeded Entries)

**Distribution summary:**

- **Total exercises:** `20` (meets requirement `>= 20`)
- **By primary muscle group:** `Legs` (4), `Chest` (4), `Back` (4), `Shoulders` (3), `Arms` (3), `Core` (2) — all 6 canonical groups covered
- **By category:** `Resistance` (16), `Bodyweight` (4: `push-up`, `pull-up`, `parallel-bar-dip`, `hanging-leg-raise`)
- **By default equipment:** `Barbell` (6), `Cable` (5), `Bodyweight` (4), `Dumbbell` (4), `Machine` (1)

Each row below was audited directly against [CatalogSeedData.cs](../../backend/GymTracker.Api/Data/CatalogSeedData.cs#L5-L198) for naming accuracy, canonical primary muscle group, resistance/bodyweight category alignment, equipment accuracy, and non-empty description within column limits (`id <= 64`, `name <= 120`, `description <= 512`):

| # | `id` | `name` | `primary_muscle_group` | `category` | `default_equipment` | Description present | Audit check |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `barbell-back-squat` | Barbell Back Squat | Legs | Resistance | Barbell | Yes | Verified |
| 2 | `romanian-deadlift` | Romanian Deadlift | Legs | Resistance | Barbell | Yes | Verified |
| 3 | `leg-press` | Leg Press | Legs | Resistance | Machine | Yes | Verified |
| 4 | `walking-lunge` | Dumbbell Walking Lunge | Legs | Resistance | Dumbbell | Yes | Verified |
| 5 | `barbell-bench-press` | Barbell Bench Press | Chest | Resistance | Barbell | Yes | Verified |
| 6 | `incline-dumbbell-press` | Incline Dumbbell Press | Chest | Resistance | Dumbbell | Yes | Verified |
| 7 | `cable-chest-fly` | Cable Chest Fly | Chest | Resistance | Cable | Yes | Verified |
| 8 | `push-up` | Push-Up | Chest | Bodyweight | Bodyweight | Yes | Verified |
| 9 | `conventional-deadlift` | Conventional Deadlift | Back | Resistance | Barbell | Yes | Verified |
| 10 | `barbell-bent-over-row` | Barbell Bent-Over Row | Back | Resistance | Barbell | Yes | Verified |
| 11 | `lat-pulldown` | Wide-Grip Lat Pulldown | Back | Resistance | Cable | Yes | Verified |
| 12 | `pull-up` | Pull-Up | Back | Bodyweight | Bodyweight | Yes | Verified |
| 13 | `overhead-barbell-press` | Overhead Barbell Press | Shoulders | Resistance | Barbell | Yes | Verified |
| 14 | `dumbbell-lateral-raise` | Dumbbell Lateral Raise | Shoulders | Resistance | Dumbbell | Yes | Verified |
| 15 | `face-pull` | Rope Face Pull | Shoulders | Resistance | Cable | Yes | Verified |
| 16 | `dumbbell-bicep-curl` | Dumbbell Bicep Curl | Arms | Resistance | Dumbbell | Yes | Verified |
| 17 | `tricep-rope-pushdown` | Tricep Rope Pushdown | Arms | Resistance | Cable | Yes | Verified |
| 18 | `parallel-bar-dip` | Parallel Bar Dip | Arms | Bodyweight | Bodyweight | Yes | Verified |
| 19 | `hanging-leg-raise` | Hanging Leg Raise | Core | Bodyweight | Bodyweight | Yes | Verified |
| 20 | `cable-woodchopper` | Cable Woodchopper | Core | Resistance | Cable | Yes | Verified |

---

## 4. Predefined Program Templates (3 / 3 Templates, 12 Prescriptions)

All three seeded templates in [CatalogSeedData.cs](../../backend/GymTracker.Api/Data/CatalogSeedData.cs#L200-L364) cover all three experience levels (`Beginner`, `Intermediate`, `Advanced`), reference valid catalogue exercise IDs, use contiguous `display_order` values (`1..4`), specify positive sets/reps/rest intervals, and set `target_load_kg = null` for the bodyweight exercise (`hanging-leg-raise`):

| Template `id` | Name | Level | Order | `exercise_id` | Sets × Reps | Target load (kg) | Rest (s) | Audit check |
| --- | --- | --- | ---: | --- | --- | --- | ---: | --- |
| `full-body-foundation` | Full Body Foundation | Beginner | 1 | `barbell-back-squat` | 3 × 8 | 40 | 120 | Verified |
| `full-body-foundation` | Full Body Foundation | Beginner | 2 | `barbell-bench-press` | 3 × 8 | 35 | 120 | Verified |
| `full-body-foundation` | Full Body Foundation | Beginner | 3 | `barbell-bent-over-row` | 3 × 10 | 30 | 90 | Verified |
| `full-body-foundation` | Full Body Foundation | Beginner | 4 | `hanging-leg-raise` | 3 × 12 | `null` (Bodyweight) | 60 | Verified |
| `upper-lower-strength` | Upper / Lower Strength Split | Intermediate | 1 | `barbell-bench-press` | 4 × 6 | 60 | 150 | Verified |
| `upper-lower-strength` | Upper / Lower Strength Split | Intermediate | 2 | `overhead-barbell-press` | 3 × 8 | 40 | 120 | Verified |
| `upper-lower-strength` | Upper / Lower Strength Split | Intermediate | 3 | `barbell-back-squat` | 4 × 6 | 80 | 150 | Verified |
| `upper-lower-strength` | Upper / Lower Strength Split | Intermediate | 4 | `romanian-deadlift` | 3 × 8 | 70 | 120 | Verified |
| `push-pull-legs-hypertrophy` | Push / Pull / Legs Hypertrophy | Advanced | 1 | `incline-dumbbell-press` | 4 × 10 | 24 | 90 | Verified |
| `push-pull-legs-hypertrophy` | Push / Pull / Legs Hypertrophy | Advanced | 2 | `lat-pulldown` | 4 × 10 | 55 | 90 | Verified |
| `push-pull-legs-hypertrophy` | Push / Pull / Legs Hypertrophy | Advanced | 3 | `leg-press` | 4 × 12 | 120 | 120 | Verified |
| `push-pull-legs-hypertrophy` | Push / Pull / Legs Hypertrophy | Advanced | 4 | `dumbbell-lateral-raise` | 3 × 15 | 10 | 60 | Verified |

---

## 5. Two-Member Review Sign-Off

Per the *Reviewed catalogue* requirement in the Requirement Analysis Report and the peer-review pairing in [Project Plan §2](../Project_Plan.md):

| Role | Team member | Scope verified | Status |
| --- | --- | --- | --- |
| **Reviewer 1 (WBS-3.1 Owner)** | Selim Efe Aytemur | Audited all 20 exercises, 3 templates (12 prescriptions), ownership/units/program-version schema, and EF Core migration state on `a9ba212`. | Signed off (2026-12-14) |
| **Reviewer 2 (Peer Reviewer)** | *Assigned on GitHub PR* | Independent verification of all 20 exercise entries (`name`, `primary_muscle_group`, `category`, `default_equipment`) and 3 templates. | Pending PR approval |

---

## 6. Reproducible Verification

Executed on `2026-12-14` against `main` (`a9ba2126e2a8c5d6ad60fab801928c378e8a3adc`):

- `dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api` → **PASS** (`No changes have been made to the model since the last migration.`)

To reproduce full database migration, rollback, and seeded catalogue verification locally (with PostgreSQL 17 running):

```bash
dotnet tool restore
dotnet ef migrations has-pending-model-changes --project backend/GymTracker.Api
dotnet ef database update --project backend/GymTracker.Api
dotnet ef database update 0 --project backend/GymTracker.Api
dotnet ef database update --project backend/GymTracker.Api
dotnet test GymTracker.slnx --filter "FullyQualifiedName~ProgramEndpointsTests"
```

Expected seeded counts after `dotnet ef database update` (also independently corroborated in [WBS-10.2 Backup and Restore Rehearsal](WBS-10.2-backup-restore.md)):

- `exercises`: **20 rows**
- `program_templates`: **3 rows**
- `program_template_exercises`: **12 rows**
