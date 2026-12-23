# GymTracker API Reference

This reference describes the backend endpoints for health and schema discovery, identity and profiles, catalogue and templates, programs and versions, published-program sharing, workout records, friendships and private workout summaries, and AI previews and planning. Paths are relative to the API host, for example `http://localhost:8080` with Docker Compose. The final section lists planned APIs.

## Health and API discovery

| Method and path | Purpose | Authentication | Success response |
| --- | --- | --- | --- |
| `GET /health` | Check whether the API process is running. This does not check database or AI-provider readiness. | Public | `200`: `{ "status": "ok" }`. |
| `GET /openapi/v1.json` | Retrieve the generated OpenAPI document with registered paths and request/response schemas. | Public | `200`: OpenAPI JSON. |

## Authentication and conventions

Every `/api/...` endpoint requires a Firebase ID token. The two public endpoints above do not require authentication. For JSON write requests, send:

```http
Authorization: Bearer <firebase-id-token>
Content-Type: application/json
```

The backend derives ownership from the token. Clients do not supply an owner UID in write requests. Owner-specific lists return only the caller's records; the catalogue and templates are shared. Program and workout resource operations return `403` when the resource exists but belongs to someone else, and `404` when it does not exist. Profile routes require the path UID to match the token UID. Missing, invalid, and expired tokens return `401`.

Program, version, workout, and scheduled session IDs are UUIDs. Exercise and template IDs are catalogue strings such as `barbell-back-squat` and `full-body-foundation`. Version numbers are integers starting at 1. JSON property names use camel case.

## Identity, profiles, and onboarding

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `POST /api/auth/session` | Verify the supplied Firebase token and initialize or load the caller's account. No request body is required. | `200`: user profile. |
| `GET /api/users/{uid}/profile` | Load the caller's profile; initialize a default account if it does not exist. | `200`: user profile. |
| `PUT /api/users/{uid}/profile` | Replace editable profile fields. | `200`: updated user profile. |
| `PUT /api/users/{uid}/onboarding` | Save profile fields, optional avatar/reminder preferences, optional structured primary goal (`primaryGoalType`), and set `onboardingCompleted` to `true`. Saves no social consent (friend requests and workout sharing remain off by default). | `200`: updated user profile. |
| `GET /api/users/{uid}/preferences` | Load the caller's training, notification, appearance, social-access, and prompt-state preferences. | `200`: user preferences. |
| `PUT /api/users/{uid}/preferences` | Partial-category update of preferences (`UC-02 A2`) without modifying demographics or untouched fields. | `200`: updated user preferences. |
| `GET /api/users/{uid}/goals` | List the caller's manual fitness goals (primary first, then active, then most recently updated). | `200`: goal array. |
| `POST /api/users/{uid}/goals` | Create a manual fitness goal (`Strength`, `Hypertrophy`, or `Endurance`); mirrors the primary goal title into `user_accounts.primary_goal`. | `201`: goal; `Location: /api/users/{uid}/goals/{goalId}`. |
| `PUT /api/users/{uid}/goals/{goalId}` | Edit an owned manual fitness goal or promote/demote primary status transactionally. | `200`: updated goal. |
| `DELETE /api/users/{uid}/goals/{goalId}` | Delete an owned manual fitness goal and promote the next active goal if needed. | `204`: no body. |
| `PUT /api/users/{uid}/avatar` | Upload or replace the caller's profile photo (WebP, JPEG, or PNG under 1 MB, base64 `imageData`; Android client compresses to WebP before upload). | `200`: `{ "imageData": "…", "updatedAtUtc": "…" }`. |
| `DELETE /api/users/{uid}/avatar` | Remove the caller's profile photo. | `204`: no body. |
| `POST /api/users/{uid}/gym-story/acknowledge` | Mark the caller's optional gym story as viewed once on the Profile screen (`gymStoryProfileViewed = true`). | `204`: no body. |

Sign-in happens through Firebase on the client. `POST /api/auth/session` does not accept an email/password, issue a new token, or create a server session cookie. Continue sending the Firebase ID token with subsequent requests. Re-establishing a session refreshes the stored email/provider metadata without clearing profile fields.

Both profile write routes accept this shape:

```json
{
  "displayName": "Can",
  "age": 21,
  "heightCm": 180,
  "weightKg": 78,
  "experienceLevel": "Intermediate",
  "primaryGoal": "Strength",
  "availableEquipment": "Barbell, dumbbells",
  "displayTimezone": "Europe/Istanbul"
}
```

| Field | Current validation |
| --- | --- |
| `displayName` | Required; trimmed value must be at most 120 characters. |
| `age` | `null` or an integer from 16 to 120. |
| `sex` | Optional `male` or `female` (compared without case, normalized to lowercase in responses). Drives the default Home dual muscle map view; also accepted by `PUT /api/users/{uid}/preferences`. |
| `heightCm` | `null` or a number greater than 0 and at most 300. |
| `weightKg` | `null` or a number greater than 0 and at most 500. |
| `experienceLevel` | Optional for profile updates and onboarding (when omitted on onboarding, preserves any saved level or defaults to `Beginner`). Allowed values: `Beginner`, `Intermediate`, `Advanced`, compared without case and normalized in responses. |
| `primaryGoal` | Optional for profile updates; non-blank for onboarding. Stored as trimmed text up to 64 characters. |
| `availableEquipment` | Optional trimmed text up to 512 characters. |
| `preferredTrainingStyles` | Optional trimmed text up to 256 characters. |
| `themePreference` | Optional `dark`, `light`, or `system` (default `dark`). |
| `measurementUnitPreference` | Optional `auto`, `kg`, or `lb` on Profile updates. Profile responses include the saved choice. `auto` is the default and follows the app's device-country rule. Stored weight, height, and training-volume values use the existing API units. |
| `workoutRemindersEnabled` | Optional boolean (default `true`). When `false`, new scheduled sessions without an explicit lead time default to `0` and FCM reminder dispatch is suppressed. |
| `defaultReminderLeadMinutes` | Optional integer from `0` to `1440` (default `30`). Used as the default lead time for newly scheduled sessions when `reminderLeadMinutes` is omitted. |
| `allowFriendRequests` | Optional boolean (default `false`; existing accounts migrated to `false` while preserving existing friendships and pending requests). Updated via `PUT /api/users/{uid}/preferences` (or `PUT /api/users/{uid}/profile`); not accepted by onboarding. |
| `allowWorkoutSharing` | Optional boolean (default `false`). Server-side sharing gate; turning it off pauses existing grants without revoking them, and turning it back on restores visibility for unrevoked grants. |
| `friendRequestsPromptAnswered` | Optional boolean (default `false`). Account-scoped flag recording whether the user answered the first-visit **Friends & Sharing** friend-request explanation; kept independent of `allowFriendRequests`. Updated via `PUT /api/users/{uid}/preferences`. |
| `workoutSharingPromptDismissed` | Optional boolean (default `false`). Account-scoped flag recording whether the user chose "Don't show this explanation again" on the workout-sharing explanation; hides only the explanation and never creates or auto-approves shares. Updated via `PUT /api/users/{uid}/preferences`. |
| `gymStory` | Optional voluntary gym history text (trimmed, up to 1500 characters). Displayed once on Profile (`gymStoryProfileViewed`) and reviewed privately by `/api/ai/review-gym-story`. |
| `displayTimezone` | Blank or omitted values default to `UTC`; otherwise trimmed, at most 64 characters, and validated against `TimeZoneInfo.TryFindSystemTimeZoneById`. |
| `progressExerciseRecordIds` | Optional array of up to 5 distinct selectable exercise IDs (global or caller-owned custom) shown in Progress -> Exercise Records. Preserves user order; empty array (`[]`) clears selection so the client displays up to 5 performed exercises alphabetically. Updated via `PUT /api/users/{uid}/preferences`. |
| `profilePersonalRecordIds` | Optional array of up to 5 distinct selectable exercise IDs (global or caller-owned custom) shown in Profile -> Personal Records, stored independently from `progressExerciseRecordIds`. Empty array (`[]`) clears selection so the client displays up to 5 recorded exercises alphabetically. Updated via `PUT /api/users/{uid}/preferences`. |

Profile updates replace the core profile fields (`displayName`, `age`, `heightCm`, `weightKg`, `experienceLevel`, `primaryGoal`, `availableEquipment`, `displayTimezone`) while optional preference/avatar/story fields only change when provided; use `PUT /api/users/{uid}/preferences` for partial-category updates without resending demographics. Profile responses include `firebaseUid`, `email`, `authProvider`, demographics (including `sex`), `experienceLevel`, `primaryGoal`, `preferredTrainingStyles`, `availableEquipment`, `themePreference`, `workoutRemindersEnabled`, `defaultReminderLeadMinutes`, `allowFriendRequests`, `allowWorkoutSharing`, `friendRequestsPromptAnswered`, `workoutSharingPromptDismissed`, `avatarData` (base64 WebP/JPEG/PNG or `null`), `gymStory`, `gymStoryProfileViewed`, `displayTimezone`, `onboardingCompleted`, `createdAtUtc`, and `updatedAtUtc`. The internal AI coaching note (`ai_internal_review`) is strictly server-side and is never returned in any user-facing response.

### Manual goals (`user_goals`)

Each manual goal has `goalType` (`Strength`, `Hypertrophy`, `Endurance`, `FatLoss`, or `OverallFitness`), editable `title` (1–64 characters), optional `targetMetric` (at most 120 characters), optional `targetDate` (`YYYY-MM-DD`), `isPrimary`, and `isActive`. PostgreSQL enforces at most one primary goal per owner (`IX_user_goals_owner_primary`), and primary goal changes transactionally mirror `title` into `user_accounts.primary_goal` for AI planning compatibility.

Invalid profile/onboarding fields return `400`. A path UID different from the authenticated UID returns `403`, even if no account exists for that path UID.

## Catalogue and templates

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/exercises` | Browse the 80 reviewed, rep-based exercises plus the caller's own custom exercises, sorted deterministically by `(primaryMuscleGroup, name, id)`. | `200`: exercise array. |
| `GET /api/exercises?muscleGroup=Legs` | Exact-match filter by primary muscle group using trimmed, case-insensitive input. Blank input returns the full caller-visible catalogue. | `200`: matching exercise array, or `[]`. |
| `GET /api/exercises?primaryTargetId=biceps` | Exact-match filter on the canonical target ID, with surrounding whitespace and case ignored. Secondary targets are excluded. Unknown IDs return an empty array. | `200`: matching exercise array. |
| `GET /api/exercises/custom` | List owner-scoped custom exercises created by the authenticated caller. | `200`: custom exercise array. |
| `POST /api/exercises/custom` | Create an owner-scoped custom exercise after explicit user confirmation (`confirmed: true`), with validated `name` (2–120 chars), `category` (`Resistance`, `Bodyweight`, or `Cardio`), canonical `primaryTargetId`, and optional `defaultEquipment`. No generated definition or instructions are required. | `201`: created `ExerciseDto` (`isCustom: true`); `400` if unconfirmed or invalid; `409` on duplicate name for the same owner. |
| `GET /api/exercises/{exerciseId}` | Retrieve one reviewed exercise or caller-owned custom exercise by trimmed, exact-case ID (including historical entries excluded from browsing). Another user's custom exercise returns `404`. | `200`: exercise object. `404`: `ApiErrorResponse`. |
| `GET /api/program-templates` | Retrieve predefined training program templates, sorted deterministically by template `id`, with prescriptions ordered by `(displayOrder, exerciseId)`. | `200`: template array with ordered hydrated exercise prescriptions. |
| `GET /api/program-templates/{templateId}` | Retrieve a single predefined training program template by trimmed, exact-case ID with ordered hydrated exercise prescriptions. | `200`: template object; `404` (`ApiErrorResponse`) if not found. |

An exercise contains `id`, `name`, `primaryMuscleGroup`, `category`, `defaultEquipment`, `description`, `primaryMuscles`, `secondaryMuscles`, and `difficulty`. List and detail responses include ordered `instructions`, `primaryTarget` (an object with `id` and `label`), `secondaryTargetIds`, `isSelectable`, and `isCustom`. Details add `force`, `mechanic`, `source`, and `sourceId` when available. Owner-scoped custom exercises (`owner_uid` non-null) are visible and usable only by their owner across catalogue browsing, workout validation, program validation, and progress aggregation; programs containing custom exercises cannot be published publicly, and custom exercises are erased during `DELETE /api/users/{uid}`. The workout and program pickers search the loaded catalogue and filter by primary or secondary muscle, equipment, and difficulty.

The catalogue migration ships a pinned snapshot of the [Free Exercise DB v1.1.0 JSON](https://github.com/yuhonas/free-exercise-db/releases/tag/v1.1.0), whose exercise data is released under [the Unlicense](https://github.com/yuhonas/free-exercise-db/blob/v1.1.0/LICENSE). The snapshot contains exercise metadata and instructions. The source's media references were removed. Existing GymTracker IDs are reused for matching exercises.

A template contains `id`, `name`, `description`, `recommendedExperienceLevel`, and `exercises`. Template exercises include the canonical `primaryTarget` and use the snapshot exercise fields described below, preserving `targetLoadKg: null` for bodyweight exercises such as `hanging-leg-raise` in `full-body-foundation`.

Defensive input bounds and error contracts:
- All four catalogue and template endpoints require a valid Firebase Bearer token and return `401` (`ApiErrorResponse`) when the token is missing, invalid, expired, issued for another project, or has an invalid issuer.
- `muscleGroup` filters containing a NUL byte (`\0`) or exceeding `64` characters after trimming return `200` with `[]` without executing a database query; partial matches and SQL wildcard characters (`%`, `_`) are matched literally and do not match.
- Detail ID lookups (`exerciseId`, `templateId`) trim surrounding whitespace, require exact-case matches, and reject blank values, values containing a NUL byte (`\0`), or trimmed values exceeding `64` characters with `404` (`ApiErrorResponse`: `"Exercise not found."` or `"Program template not found."`).

Both template GET routes share one in-memory snapshot per API instance. The first read after startup or expiration loads the predefined templates and their catalogue exercises from PostgreSQL. The default absolute expiry is 600 seconds (10 minutes) from load. Set `ProgramTemplateCache__TtlSeconds` to a positive integer in the API environment or in the Compose `.env` file to change it. After changing template seeds or their catalogue values, apply the database changes, then restart each API instance to clear its snapshot immediately. Otherwise, each instance picks up the changes on its first read after expiration.

## Programs and immutable versions

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/programs` | List the caller's active programs, most recently updated first. | `200`: program summary array, or `[]`. |
| `POST /api/programs` | Create a program from explicit exercises or a template; creates version 1. | `201`: program detail; `Location: /api/programs/{id}`. |
| `GET /api/programs/{programId}` | Read an active program with its current snapshot and version headers. | `200`: program detail. |
| `PUT /api/programs/{programId}` | Save the supplied name, description, and complete exercise list as a new version. | `200`: updated program detail. |
| `GET /api/programs/{programId}/versions/{versionNumber}` | Read an owned snapshot by version number. | `200`: version snapshot. |
| `GET /api/program-versions/{versionId}` | Read an owned snapshot directly by UUID. | `200`: version snapshot. |
| `DELETE /api/programs/{programId}` | Archive the program while retaining its snapshots. | `204`: no body. |
| `PUT /api/programs/{programId}/publication` | Publish, update, or unpublish an owned active program version. | `200`: `{ "programId": "…", "published": true }`. |

### Create and update requests

Create an explicit program with `POST /api/programs`:

```json
{
  "name": "Strength routine",
  "description": "Squat and push-up session",
  "templateId": null,
  "exercises": [
    {
      "exerciseId": "barbell-back-squat",
      "targetSets": 3,
      "targetReps": 10,
      "targetLoadKg": 40,
      "restSeconds": 90
    },
    {
      "exerciseId": "push-up",
      "targetSets": 3,
      "targetReps": 15,
      "targetLoadKg": null,
      "restSeconds": 60
    }
  ]
}
```

For a template-based create request, use:

```json
{
  "name": "My foundation program",
  "description": null,
  "templateId": "full-body-foundation",
  "exercises": null
}
```

On creation, a supplied template must exist. Missing or blank names/descriptions fall back to template values; a missing or empty exercise list falls back to the template's exercises. A non-empty exercise list overrides the template prescriptions.

For `PUT`, send the explicit-program request shape with the complete desired exercise list. Updates do not resolve template defaults; `templateId` is ignored and the original `sourceTemplateId` remains unchanged. A successful update always creates a new immutable version, even if the supplied content matches the current version.

### Program validation

| Field | Rule |
| --- | --- |
| `name` | Required after template resolution and trimming; at most 120 characters. |
| `exercises` | Between 1 and 30 entries after template resolution. |
| `exerciseId` | Must identify a reviewed catalogue exercise; surrounding whitespace is trimmed. |
| `targetSets` | Integer from 1 to 50. |
| `targetReps` | Integer from 1 to 500. |
| `targetLoadKg` | `null` or a numeric value from 0 to 1000 kilograms. |
| `restSeconds` | `null` or an integer from 0 to 3600 seconds. |

Invalid program inputs return `400`. Rejected creates do not save a program; rejected edits do not advance its version.

### Program response fields

A program summary contains `id`, `ownerUid`, `name`, `description`, `sourceTemplateId`, `currentVersionNumber`, `currentVersionId`, `createdAtUtc`, and `updatedAtUtc`.

A program detail adds:

- `currentVersion`: the current immutable snapshot.
- `versions`: headers ordered by version number, each containing `versionId`, `versionNumber`, `name`, and `createdAtUtc`.

A version snapshot contains `versionId`, `programId`, `versionNumber`, `name`, `description`, `createdAtUtc`, and `exercises`. Each snapshot exercise contains `exerciseId`, `exerciseName`, `primaryMuscleGroup`, `primaryTarget`, `category`, `displayOrder`, `targetSets`, `targetReps`, `targetLoadKg`, and `restSeconds`. Exercise order follows the input list, starting at `displayOrder: 1`.

After archival, the program disappears from the active list. Its regular detail, update, and delete endpoints return `404`, but both version lookup endpoints remain available to its owner. Existing workout references continue to resolve to their original snapshots.

### Published programs and imports

All sharing routes require a Firebase ID token. Any authenticated trainee can browse a published program. Publication is owner-controlled and pins one immutable version:

```http
PUT /api/programs/616aef50-680d-468b-8052-715ed3f4954a/publication
Authorization: Bearer <firebase-id-token>
Content-Type: application/json

{ "published": true, "versionId": "0b0c5b0e-6f0a-4a53-9f0e-0f6f3c1f7a52" }
```

Send the `versionId` that the owner previewed. If it is the program's current version, it becomes the public version, replacing any older one in the same transaction. If the program has changed since the preview, the request returns `409` and the existing publication stays as it was. Repeating a request for the version that is already public is safe. Publishing returns `428` until the owner accepts the current community terms.

`versionId` is optional. Without it, the first `published: true` request pins the current version and repeating it keeps the same pinned version. If the owner edits the program while it is published, the new version stays private until the owner publishes it. `published: false` clears the pin and removes the plan from public browsing and future imports. Archiving also clears publication. An archived or missing plan returns `404`; a different owner receives `403`.

Browse public titles in stable UUID order using keyset pagination:

```http
GET /api/shared-programs?pageSize=20
GET /api/shared-programs?pageSize=20&afterId=<nextCursor>
```

`pageSize` defaults to 20 and must be from 1 to 50. The response contains `items` with only `id` and `title`, plus `nextCursor` (the last item ID when another page exists, otherwise `null`). Use that cursor as `afterId`; UUIDs are opaque identifiers and are not sequential counters.

Read the published structured plan with `GET /api/shared-programs/{programId}`:

```json
{
  "id": "616aef50-680d-468b-8052-715ed3f4954a",
  "title": "Strength routine",
  "exercises": [
    {
      "exerciseId": "barbell-back-squat",
      "exerciseName": "Barbell Back Squat",
      "displayOrder": 1,
      "targetSets": 3,
      "targetReps": 10,
      "targetLoadKg": 40,
      "restSeconds": 90
    }
  ]
}
```

Public responses contain the title and structured catalogue exercise targets only. They omit descriptions, notes, owner and profile data, template metadata, version history, and timestamps. `exerciseName` comes from the reviewed catalogue. Unpublished, archived, and missing plans all return `404` from public detail and import routes.

Import a published plan using a caller-scoped UUID idempotency key:

```http
POST /api/shared-programs/616aef50-680d-468b-8052-715ed3f4954a/imports
Authorization: Bearer <firebase-id-token>
Idempotency-Key: 071bc18e-876a-46b4-8820-bfa727023a3a
```

The first successful request returns `201`, `Location: /api/programs/{newProgramId}`, and `{ "programId": "…", "replayed": false }`. Retrying the same source with the same key for that caller returns `200` with the same program ID and `replayed: true`, even if the source was later unpublished or archived. The key is scoped to the authenticated caller, so another caller may use the same UUID independently. Reusing a caller's key for a different source returns `409`; use a new UUID for a separate import. A different key creates a new independent copy only while the source is published.

Each import creates a new program owned by the importer with its own program, version, and exercise IDs, version 1, and the pinned title and target data. The copy has no description or source-template ID and stores no source-program relationship. Later source edits, publication changes, or archival do not change or remove the imported program; it can be edited or archived through the normal owner program routes.

## Progress and transformation

All routes below require the caller's Firebase bearer token and return only that caller's records.

| Method and path | Purpose |
| --- | --- |
| `GET /api/progress?weeks=8` | Server-computed progress for the latest 4, 8, or 12 Monday-based calendar weeks in the caller's profile timezone (default 8), including session count, resistance volume in kg-reps, bodyweight repetitions, primary-muscle set counts, per-exercise weekly and period-best load/repetition records, current profile weight, complete workout history, and deterministic achievement badges. |
| `GET /api/progress/muscles/current-week` | Six primary-muscle set counts for the caller's current Monday–Sunday week in their profile display timezone. |
| `GET /api/progress/body-map/current-week` | Owner-scoped body-map statuses derived from saved workouts and primary-muscle set counts for the current Monday–Sunday week in the profile display timezone. |
| `GET /api/progress/home-summary` | Combined owner-scoped Home dashboard payload: current-week body map, today's scheduled/completed session (or latest active program), weekly KPIs + Mon–Sun daily activity + 8-week volume trend, 30-day consistency + streaks, pending joint workout invitations, curated daily motivation quote, and deterministic achievement badges. |
| `GET /api/progress/photos` | List the caller's transformation photo pairs, including base64 image data. |
| `PUT /api/progress/photos/{pose}/{slot}` | Upsert one photo and its metadata; `slot` is `0` or `1`. |
| `DELETE /api/progress/photos/{pose}/{slot}` | Remove one photo. |

### Progress metrics and periods

`GET /api/progress` accepts the optional `weeks` query parameter with values `4`, `8`, or `12`. It defaults to eight weeks and returns `400` for other values. The current Monday-to-Monday week counts as the last week in the selected range. `startDate` is each week's local Monday (`yyyy-MM-dd`). The API converts the inclusive start and exclusive end of each local week to UTC, preserving calendar-day grouping across daylight-saving changes. Future-dated workouts remain in `history`. Completed-session metrics include workouts through the current time. If the account has no usable display timezone, the endpoint uses `UTC`.

`weeks` returns oldest to newest. Each item retains `startDate`, `sessions`, `volumeKg`, and `bodyweightRepetitions`. Session count is the number of completed workout records in that week. `volumeKg` is the sum of `repetitions × loadKg` for resistance sets with an explicit load; `loadKg: 0` is a valid load and contributes zero volume, while a missing (`null`) load is excluded. `bodyweightRepetitions` sums repetitions for exercises in the `Bodyweight` category. `weightedRepetitions` sums repetitions from resistance sets with a positive recorded load. `muscles` counts performed sets by each exercise's primary muscle over the selected period.

`metrics` includes every exercise used in the selected period, sorted by exercise label (case-insensitive, then ordinal) and exercise ID. Each metric retains `label`, `exerciseId`, `weeklyBestKg`, and `weeklyBestRepetitions`; these arrays have one point per returned week, oldest first. Missing weekly records are `null`. `bestLoadKg` and `bestRepetitions` report the maximum in the entire selected period. Load records use explicit loads for resistance exercises only, including a real `0` kg value; bodyweight exercises have no load record. Repetition records apply to both resistance and bodyweight exercises. The selected period applies to all progress calculations, while `history` remains the caller's complete workout history so edits and deletions can be applied to any record. Each request recalculates these values from saved workouts, so edits and deletions appear on the next request.

Workout history items include the optional `programVersionId` as well as `id`, `performedAtUtc`, and ordered `sets`. Clients editing a history entry should preserve this reference when sending the full replacement to `PUT /api/workouts/{workoutId}`.

See the [hand-calculated metric fixtures](WBS-7.1-Progress-Metric-Fixtures.md) for expected values before and after editing or deleting a workout.

For example, a 4-week response excerpt includes four points per metric series. The full response also contains `muscles` and `currentWeightKg`, and `history` contains every saved workout:

```json
{
  "weeks": [
    { "startDate": "2026-11-16", "sessions": 0, "volumeKg": 0, "bodyweightRepetitions": 0 },
    { "startDate": "2026-11-23", "sessions": 1, "volumeKg": 0, "bodyweightRepetitions": 0 },
    { "startDate": "2026-11-30", "sessions": 0, "volumeKg": 0, "bodyweightRepetitions": 0 },
    { "startDate": "2026-12-07", "sessions": 0, "volumeKg": 0, "bodyweightRepetitions": 0 }
  ],
  "metrics": [
    {
      "label": "Barbell Bench Press",
      "exerciseId": "barbell-bench-press",
      "weeklyBestKg": [null, 0, null, null],
      "weeklyBestRepetitions": [null, 10, null, null],
      "bestLoadKg": 0,
      "bestRepetitions": 10
    }
  ],
  "history": [
    {
      "id": "616aef50-680d-468b-8052-715ed3f4954a",
      "performedAtUtc": "2026-11-24T18:00:00+00:00",
      "programVersionId": null,
      "sets": [{ "exerciseId": "barbell-bench-press", "repetitions": 10, "loadKg": 0 }]
    }
  ]
}
```

Valid poses are `Front`, `Back`, `Left Side`, and `Front Flexed`. Photo input has `takenAtUtc`, optional `weightKg`, `fatPercent`, `score`, and optional base64 `imageData`. Images must be JPEG or PNG and at most 1,000,000 decoded bytes. The backend stores images privately in PostgreSQL.

### Body map response and calculation

`GET /api/progress/body-map/current-week` evaluates only the authenticated caller's saved workout records performed at or before the current time (excluding future-dated records). It determines the caller's current Monday 00:00 through next Monday 00:00 window using DST-safe midnight conversion in their profile `displayTimezone` (falling back to `UTC`), checks whether the account has any completed workouts on record (`hasWorkoutHistory`), and counts each set saved during that week once under its exercise's canonical primary target. Current-week, home-summary, and period results include all 15 targets, including zero-count entries. Each target row has `targetId`, `label`, and `sets`; body-map rows also include `status`. `GET /api/progress/muscles/current-week` applies the same DST-safe current-week bounds and future-workout exclusion.

```json
{
  "hasWorkoutHistory": true,
  "groups": [
    { "targetId": "neck", "label": "Neck", "sets": 0, "status": "rest" },
    { "targetId": "trapezius", "label": "Trapezius", "sets": 0, "status": "rest" },
    { "targetId": "shoulder", "label": "Shoulder", "sets": 8, "status": "building" },
    { "targetId": "chest", "label": "Chest", "sets": 4, "status": "low" },
    { "targetId": "back-wing", "label": "Back / Wing", "sets": 0, "status": "rest" },
    { "targetId": "erector-spinae", "label": "Erector Spinae", "sets": 0, "status": "rest" },
    { "targetId": "biceps", "label": "Biceps", "sets": 12, "status": "strong" },
    { "targetId": "triceps", "label": "Triceps", "sets": 2, "status": "low" },
    { "targetId": "forearm", "label": "Forearm", "sets": 0, "status": "rest" },
    { "targetId": "abs-core", "label": "Abs / Core", "sets": 0, "status": "rest" },
    { "targetId": "leg", "label": "Leg", "sets": 6, "status": "building" },
    { "targetId": "calf", "label": "Calf", "sets": 0, "status": "rest" },
    { "targetId": "hips", "label": "Hips", "sets": 0, "status": "rest" },
    { "targetId": "cardio", "label": "Cardio", "sets": 0, "status": "rest" },
    { "targetId": "full-body", "label": "Full Body", "sets": 0, "status": "rest" }
  ]
}
```

| Condition | `status` | Mobile map meaning |
| --- | --- | --- |
| `hasWorkoutHistory: false` (no completed workouts ever) | `starting` | Red starting state across anatomical targets |
| `hasWorkoutHistory: true` and `sets == 0` this week | `rest` | Nearly black (Rest) |
| `hasWorkoutHistory: true` and `1–5` sets this week | `low` | Red (Low) |
| `hasWorkoutHistory: true` and `6–11` sets this week | `building` | Yellow (Building) |
| `hasWorkoutHistory: true` and `12+` sets this week | `strong` | Green (Strong) |

The client colors each anatomical path using its target's status. Tapping a path or a labeled control opens weekly sets, status, and the primary-target exercise list. Exercise detail shows equipment and ordered instructions. Labeled controls include Cardio and Full Body, which have no silhouette path. Decorative paths stay neutral. Workout edits and deletions take effect on the next request. Historical counts can move from former broad groups to their precise target after migration. API failures have a retry state.

The [exercise target contract and review](evidence/exercise-target-contract.md) lists target IDs, labels, existing map paths, classification decisions, and source evidence.

### Home summary response

`GET /api/progress/home-summary` returns five owner-scoped sections calculated in the caller's profile `displayTimezone` (default `UTC`), excluding future-dated workouts (`performedAtUtc > nowUtc`) from completed-workout metrics, body map, and streaks:

- `bodyMap`: same shape and status rules as `GET /api/progress/body-map/current-week`, plus optional `previousWeekGroups` (previous Monday–Sunday set counts per target for radar comparison).
- `todaySession`: today's next non-cancelled scheduled session (`source: "scheduled"`), today's completed session (`source: "completed"` with `completedSets` and `completedVolumeKg`), or the caller's most recently updated active program (`source: "recent_program"`), including its ordered `exercises`; `null` when none exist.
- `weeklySummary`: current vs. previous Monday–Sunday `sessions`, `totalSets`, `totalReps`, resistance `volumeKg` (kg-reps), `bodyweightReps`, seven `dailyActivity` entries (`M`–`S`, with `sets`, `reps`, `sessions`, `isToday`), `weeklyVolumeTrend` (eight Monday-based resistance volumes, oldest to current), `weeklyBodyweightTrend` (eight Monday-based bodyweight rep totals, oldest to current), and `weeklyTrend` (eight structured weekly points with `startDate`, `volumeKg`, `bodyweightReps`, `sessions`, and `sets`).
- `consistency`: `currentStreakDays`, `bestStreakDays` (both count distinct active workout days only; up to 4 consecutive rest days between workouts keep a streak alive, while 5 or more consecutive rest days reset the streak), `sessionsLast30Days`, `sessionsThisWeek`, `sessionsLastWeek`, `last30Days` (30 booleans ending on today), and `daysSinceStart` (1-indexed local calendar days since the earlier of account creation or first logged workout, enabling cold-start Day 1-to-today progression before Day 30).
- `pendingInvitations`: up to three pending, non-cancelled, uncompleted joint workout invitations starting today or later addressed to the caller (`invitationId`, `sessionId`, `ownerUid`, `ownerDisplayName`, `programName`, `startAtUtc`, `displayTimezone`). Clients accept or decline via `PUT /api/joint-workout-invitations/{invitationId}/response`.
- `dailyMotivation`: deterministic curated daily quote selected from the 50-quote catalog in `DailyMotivationQuotes.cs` based on the caller's local calendar day and account creation date.
- `badges`: array of three deterministic achievement badges evaluated on read over the caller's completed workouts (`performedAtUtc <= nowUtc`).

### Achievement badges and daily motivation (WBS-13.1)

Both `GET /api/progress` and `GET /api/progress/home-summary` return `badges`, recomputed deterministically on every request from the caller's saved workout records with `performedAtUtc <= nowUtc` in their profile `displayTimezone` (default `UTC`). Because badges are derived rather than cached, editing or deleting workouts immediately updates progress and revokes any badge that no longer qualifies.

| Badge ID | Title | Deterministic rule | Progress metric (`currentValue` / `targetValue`) | `earnedAtUtc` |
| --- | --- | --- | --- | --- |
| `first-workout` | First Step | At least 1 completed workout | Total completed workouts / `1` | Earliest completed workout timestamp, or `null` |
| `three-day-streak` | 3-Day Streak | Best streak of at least 3 consecutive local calendar days with a completed workout | Best consecutive-day streak / `3` | Earliest workout timestamp on the day the first 3-day streak was completed, or `null` |
| `ten-set-session` | 10-Set Session | At least 10 logged sets in a single completed workout | Maximum set count in a single workout / `10` | Earliest qualifying 10+ set workout timestamp, or `null` |

Each item contains `id`, `title`, `description`, `ruleSummary`, `earned`, `currentValue`, `targetValue`, and `earnedAtUtc`.

## Workout records

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/workouts` | List the caller's workouts by performed time descending, then ID ascending. | `200`: workout array, or `[]`. |
| `POST /api/workouts` | Create a workout and its ordered set list together. | `201`: workout; `Location: /api/workouts/{id}`. |
| `GET /api/workouts/{workoutId}` | Read a workout and all of its sets. | `200`: workout. |
| `PUT /api/workouts/{workoutId}` | Replace performed time, program-version reference, and the entire ordered set list. | `200`: updated workout. |
| `DELETE /api/workouts/{workoutId}` | Permanently delete the workout and its sets. | `204`: no body. |

The list endpoint currently returns all matching records without pagination or date filters. Sets are managed through the workout request; there are no separate set routes.

### Create and update requests

Both `POST` and `PUT` accept:

```json
{
  "operationId": "6b7c6b5d-986f-4dc0-a085-0e935f19579c",
  "performedAtUtc": "2026-11-09T18:00:00Z",
  "programVersionId": null,
  "sets": [
    { "exerciseId": "barbell-back-squat", "repetitions": 10, "loadKg": 40 },
    { "exerciseId": "barbell-back-squat", "repetitions": 8, "loadKg": 45 },
    { "exerciseId": "push-up", "repetitions": 15, "loadKg": null }
  ]
}
```

`operationId` is a required, non-empty UUID generated by the client for each queued create or edit. Retrying the same operation ID with the same request returns the original status and response without applying the write twice. Reusing an operation ID for a different method, workout, or payload returns `409 Conflict`. Operation IDs are scoped to the authenticated user.

Each array entry represents one performed set. Repeated exercise IDs are valid. The response preserves array order. `loadKg: null` represents a bodyweight set; zero is also a valid numeric load.

To associate a workout with a program, replace `programVersionId: null` with the program detail's `currentVersionId` or another owned version UUID. The version must exist and belong to the caller. An archived program's retained versions are also accepted. The workout may contain exercises or loads different from its program prescription.

`PUT` is a full replacement: include every set that should remain. Omitted sets are deleted, additional entries are added, and `programVersionId: null` removes the program reference. At least one set must remain. Editing or archiving a program does not automatically change a workout's reference; an explicit workout update can select a different owned version.

### Workout validation and persistence

| Field | Rule |
| --- | --- |
| `performedAtUtc` | Required, non-default timestamp. Send ISO 8601 with `Z` or an explicit offset. The backend normalizes it to UTC. |
| `programVersionId` | Optional UUID. Unknown version: `400`; another owner's version: `403`. |
| `sets` | Required array with 1–1500 entries; entries must not be null. |
| `exerciseId` | Required catalogue ID; surrounding whitespace is trimmed. |
| `repetitions` | Integer from 1 to 500. |
| `loadKg` | `null` or a numeric value from 0 to 1000 with at most two decimal places. |

Loads are already in kilograms; there is no unit-conversion parameter. A string such as `"40 lb"` is rejected with `400`.

The backend validates the full request before changing the workout. Workout, set, and operation-receipt writes commit in one database transaction; failed writes roll back together. A failed update preserves the previous performed time, program reference, and sets. Creating a workout also creates a local account record if one does not exist for the authenticated UID. The server applies edits in the order it receives them; clients must send queued writes in order for last-synchronized-write-wins behavior.

### Workout response example

```json
{
  "id": "616aef50-680d-468b-8052-715ed3f4954a",
  "performedAtUtc": "2026-11-09T18:00:00+00:00",
  "programVersionId": null,
  "sets": [
    { "exerciseId": "barbell-back-squat", "repetitions": 10, "loadKg": 40 },
    { "exerciseId": "barbell-back-squat", "repetitions": 8, "loadKg": 45 },
    { "exerciseId": "push-up", "repetitions": 15, "loadKg": null }
  ]
}
```

Workout responses expose `id`, `performedAtUtc`, `programVersionId`, and `sets`. Internal set IDs, owner UID, and audit timestamps are not included.

## AI provider, workout previews, and planning

## Scheduled sessions

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `POST /api/scheduled-sessions` | Schedule a session in the caller's display timezone. | `201` with the session and its resource path in `Location`. |
| `GET /api/scheduled-sessions?from={utc}&to={utc}` | List the caller's sessions in a UTC half-open range of at most 366 days, including cancelled and completed sessions. | `200` with an ordered array. |
| `GET /api/plan/calendar?fromDate={yyyy-MM-dd}&toDate={yyyy-MM-dd}` | List the caller's sessions and performed workouts in a half-open range of at most 366 calendar days in the current profile timezone. | `200` with `displayTimezone`, `localNow`, `sessions`, and `workouts`. |
| `PUT /api/scheduled-sessions/{sessionId}` | Move an owned active session using the caller's current display timezone. | `200` with the updated session. |
| `DELETE /api/scheduled-sessions/{sessionId}` | Mark an owned session cancelled. | `200` with the saved session and its original cancellation timestamp on repeated requests. |

Schedule requests accept `localStart` and optional `programVersionId` and `reminderLeadMinutes` (0–1440, default 30). The program version must belong to the caller: an unknown version returns `400` and another owner's version returns `403`. Responses include those fields and `completedWorkoutId`. A workout create request can include `scheduledSessionId` to link a completed workout to an active session with the same program version; another owner's session returns `403`. Reminders require FCM service-account JSON in `Fcm__ServiceAccountJson`; the dispatcher checks cancellation and completion immediately before sending. A lead time of zero disables reminders.

Create and move interpret the offset-free wall time in the profile timezone and return `400` when the resolved start is at or before the server clock. A missing local time moves forward to the first valid minute. A repeated local time uses its first occurrence. Read responses display session times in the current profile timezone while preserving `startAtUtc`. Calendar workout summaries include `id`, `performedAtUtc`, `localPerformedAt`, and `programVersionId`, including workouts with no scheduled session. New sessions inherit the profile reminder lead when it is omitted. Moves retain a session's lead when it is omitted and rearm the reminder when the start changes.

`PUT /api/devices/{deviceId}` registers or refreshes `{ "token": "...", "platform": "android" }` for the caller using a persistent per-install UUID; `DELETE /api/devices/{deviceId}` removes an owned device registration with no request body. The mobile Plan screen requests notification permission when a reminder is selected, refreshes authorized devices on app launch and token rotation, and performs a best-effort unregister on sign-out. The reminder service automatically prunes tokens rejected by FCM (`UNREGISTERED` / `INVALID_ARGUMENT`) and expires stale registrations older than 60 days. Keep Firebase service-account credentials out of source control.
`GET /api/devices/reminders/available` reports whether FCM credentials are configured.

## Workout coach (four-purpose AI gateway)

The AI Coach exposes four server-owned coaching purposes — `logging` (Log workouts), `insights` (Training insights), `nutrition` (Nutrition coach), and `program_creation` (Create a program) — plus `legacy` for pre-existing unclassified conversations. A partial unique database constraint on `(owner_uid, purpose)` guarantees one persistent thread per active purpose per account across devices, while existing unclassified threads remain accessible under `purpose=legacy`.

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/coach/conversations/status` | Return whether live AI chat is configured (`available`) and the active `purposes` list; no API key is exposed. | `200`: `{ "available": true, "purposes": ["logging", "insights", "nutrition", "program_creation"] }`. |
| `GET /api/coach/conversations?purpose=<optional>` | List the caller's conversations with `id`, `purpose`, `createdAtUtc`, and `updatedAtUtc`, optionally filtered by `purpose` (including `legacy`). | `200`: conversation summary array; `400` on unknown purpose. |
| `POST /api/coach/conversations` | Create or retrieve a conversation. Passing `{ "purpose": "logging" \| "insights" \| "nutrition" \| "program_creation" }` creates (`201`) or idempotently returns (`200`) the owner's unique thread for that purpose. Omitting the body creates a `legacy` thread (`201`) for backward compatibility. | `201` or `200`: `{ id, purpose, createdAtUtc, updatedAtUtc }`. |
| `GET /api/coach/conversations/{id}` | Read the caller's conversation `purpose` and messages in order, including timestamps, any saved image, and any validated program draft attached to an assistant message. | `200`: `{ id, purpose, createdAtUtc, updatedAtUtc, messages, pendingProgramDrafts }`; pending program-creation cards include their stable `draftId` and are returned in generation order. `404` if missing or not owned. |
| `DELETE /api/coach/conversations/{id}/program-drafts/{draftId}` | Discard one pending card without touching library programs. Safe to retry; only matching owner-scoped cards are removed. | `204`, including an already discarded card. |
| `POST /api/coach/conversations/{id}/messages` | Submit `{ "text": "...", "imageData"?: "<base64 JPEG/PNG>", "purpose"?: "...", "requireDataAccess"?: false }`. The server always routes using the stored `conversation.Purpose` and server-owned system instructions (never accepting client system prompts) and rejects a mismatched optional `purpose` with `400 PurposeMismatch`. Does not modify workouts, programs, exercises, or nutrition tables. | `200`: `{ text, program, createdAtUtc, purpose, limitedContext, permissionStatus }`. |
| `GET /api/coach/permissions` | Return per-purpose data-access consent state (`unset`, `granted`, `declined`, `revoked`) for workout history and goals across all four active purposes. | `200`: permission state array. |
| `PUT /api/coach/permissions/{purpose}` | Store `{ "granted": true \| false }` for an active purpose (`granted`, `declined`, or `revoked`). | `200`: updated permission state. |
| `DELETE /api/coach/permissions/{purpose}` | Revoke workout history and goals access (`status: "revoked"`) for an active purpose. | `200`: updated permission state. |
| `POST /api/coach/logging-draft` | Parse a workout note with `text`, optional `workoutDate` (`YYYY-MM-DD`), and optional `conversationId`. With `interactive: true`, a logging conversation is required, and the request can include `pendingWorkoutNote`, `pendingWorkoutDate`, or `imageData`. | `200` with `status` of `ready`, `needs_clarification`, or `reply` (interactive only). Draft responses include `originalText`, `proposedWorkoutDate`, `exercises`, `unresolvedFields`, and `clarificationQuestion`. Interactive responses include `continuesDraft` and `createdAtUtc` and record the chat turn. Workouts still require separate approval. |
| `POST /api/coach/logging-history-import` | Submit multiline `text` with up to seven dated workout blocks. Each block starts with `DD.MM.YYYY` or `YYYY-MM-DD` followed by the exercises and sets for that date. | `200` with `workouts`, each containing `name` and a logging `draft`. One AI request parses the paste. Each workout is edited and approved separately through the usual workout save flow. |

For program-creation chat, each proposed workout has a stable `draftId`. To save a reviewed card, send its ID as `clientProgramId` plus its `coachConversationId` to `POST /api/programs`. Successful creation consumes that card atomically. An identical retry returns the existing program; different creation details or a previously discarded card return `409`, not a successful save. Reopening a conversation does not regenerate workouts or revive consumed cards.

Purpose-specific data access and safety rules:
- **Per-purpose consent**: Before assembling workout history, goals, gym story, or progress metrics into model context, the gateway checks `coach_purpose_permissions` for `(owner_uid, purpose)`. When permission is `unset`, `declined`, or `revoked`, chat remains available with limited context (`limitedContext: true`) and never injects personal history/goals into the prompt; requests requiring personal data access (`requireDataAccess: true` or `POST /api/ai/program-proposal` with a `program_creation` `conversationId`) return `403` with `failureReason: "MissingPermission"`.
- **Logging flow**: `/api/coach/logging-draft` never silently invents a load, unit (kg/lb), date, or exercise identity, and never persists workouts or custom exercises. Unmatched exercises with an unknown muscle region ask for the region in chat (`unresolvedFields` includes `"muscle_region"`, `regionKnown: false`) before offering confirmation; once the canonical region is known (`regionKnown: true`), the client shows an inline confirmation card and only explicit user confirmation (`POST /api/exercises/custom` with `confirmed: true`) creates the custom exercise. Approving the edited workout draft saves via `POST /api/workouts` with an idempotent UUID `operationId`.
- **Insights**: Uses saved goals, experience, gym story, and internal review alongside recorded workout counts and the last 30 days versus the prior 30 days. It can compare loads for the same exercise at the same rep count and summarize recent sets by primary muscle. It flags `insufficientHistory` when fewer than two workouts are recorded. Access must be granted for personal training context.
- **Nutrition**: Provides chat-only meal and timing discussion with a visible AI disclaimer notice; never logs food or creates saved meal-plan records.
- **Program creation**: `POST /api/coach/conversations/{id}/program-draft` accepts the same message body as the chat endpoint for a caller-owned Create a Program conversation. One AI request returns a chat reply and `programs`, an array with up to seven editable workout drafts. Drafts require access permission. Each approved workout is saved individually through `POST /api/programs`. The optional `clientProgramId` UUID lets a retry return the same owned program. `POST /api/ai/program-proposal` continues to support existing callers.
- **Typed coach gateway errors** include `400` (`PurposeMismatch`, `InputTooLarge`, `InvalidInput`), `403` (`MissingPermission`), `422` (`MalformedOutput`, `SchemaValidationFailed`), `429` (`QuotaExhausted`, `Disabled`), `503` (`ProviderUnavailable`, `NotConfigured`, `Cancelled`, `Refused`, `IncompleteOutput`), and `504` (`Timeout`).

In program-creation chats with permission, the assistant may attach a validated `program` draft to a concrete routine. Legacy conversations also support drafts. **Review program** opens that exact draft, without calling the AI again. Only **Save Program** submits it to `POST /api/programs`; canceling generation or discarding edits leaves the library unchanged.

Coach messages are limited to 1000 characters (logging-draft notes up to 2000 characters); images are limited to 1 MB. A message can contain text, one image, or both. The server uses a 30-second timeout/cancellation window and stores the user's message together with the successful reply. A failed or cancelled generation does not add either message. The mobile app caches card-to-conversation IDs in owner-scoped local storage and reconciles them with `GET /api/coach/conversations` on launch so the server remains authoritative after reinstall.

Create and move requests take a local date and time such as `{"localStart":"2028-03-27T18:30:00"}`. Supply hours and minutes, with optional seconds and up to six fractional digits. The API obtains the timezone from the caller's profile and stores it with the converted UTC instant. A caller creating their first session without a local account starts with the default `UTC` timezone.

The response contains `id`, `localStart` as a datetime without an offset, `startAtUtc`, `displayTimezone`, and `cancelledAtUtc` (initially `null`). Cancellation preserves the scheduled time and timezone. Invalid time formats, offsets in the input, unrecognized profile timezones, and local times skipped or repeated during a clock change return `400`. Moving a cancelled session returns `409`. For move and cancel, a session owned by someone else returns `403` and a missing session returns `404`.

## Joint workouts

Joint workouts reuse an existing scheduled session. Each invitee gets a separate invitation and keeps their own workout records in `GET /api/workouts`; workout history is not shared through the joint-workout APIs.

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `POST /api/scheduled-sessions/{sessionId}/invitations` | Invite a user to an owned active scheduled session. | `201` with the invitation and its resource path in `Location`; `200` when the same invitation already exists. |
| `GET /api/joint-workout-invitations` | List invitations for sessions owned by the caller or addressed to the caller. | `200` with the caller-visible invitations. |
| `GET /api/joint-workout-invitations/{invitationId}` | Read an invitation as its owner or invitee. | `200` with the invitation. |
| `PUT /api/joint-workout-invitations/{invitationId}/response` | Accept or decline an invitation addressed to the caller. | `200` with the saved invitation state. |
| `DELETE /api/joint-workouts/{sessionId}` | Cancel a shared session as its owner or an accepted invitee. | `200` with the saved session cancellation state. |

An invite request contains `{"inviteeUid":"firebase-user-uid"}`. The invitee must already have a local account, and the owner cannot invite themselves. The invitation response contains `id`, `sessionId`, `participantUid` (the other participant), `role` (`owner` or `invitee`), `status` (`pending`, `accepted`, or `declined`), `startAtUtc`, `displayTimezone`, `cancelledAtUtc`, `createdAtUtc`, `respondedAtUtc`, `participantDisplayName` (`Training partner` when the account has no name), `programName` (or `null`), and `isCompleted` (the owner has logged the session). Owners see their invitees; invitees see the session owner. Other users cannot read an invitation.

Respond with `{"decision":"accepted"}` or `{"decision":"declined"}`. Only the addressed invitee can respond. An invitation can move from `pending` to either response once. Repeating the same response returns the original response timestamp. Trying to change an accepted or declined response returns `409`. A cancelled or completed session rejects new invitations and responses with `409`. For an active session, repeating an invite for the same UID returns the existing invitation, including any prior response.

The joint cancellation endpoint is available only for sessions with at least one invitation. The session owner and accepted invitees can cancel it; a pending or declined invitee and unrelated users cannot. Cancellation writes the existing `scheduled_sessions.cancelled_at_utc` field, so the shared cancellation state is available to scheduled-session reminder processing. Repeated cancellation preserves the original timestamp. Cancelling a completed session returns `409`. Use `DELETE /api/scheduled-sessions/{sessionId}` for an ordinary session without invitations.

The owner and every accepted invitee are reminded separately, once per start time. The owner's reminder uses the session's `reminderLeadMinutes`; an invitee's uses their own `defaultReminderLeadMinutes`. Turning off `workoutRemindersEnabled` stops only that person's reminder. Moving the session to a new time reminds invitees again. Cancelling or completing the session stops all unsent reminders. Only one API instance dispatches reminders at a time, so running several instances does not send duplicates.

### Developer coach provider test

`POST /api/coach/provider-test` requires a Firebase bearer token and an `X-Coach-Test-Credential` header matching the server's separate `Ai__DeveloperTest__Credential`. With `Ai__DeveloperTest__Enabled` off or the credential unset, the authenticated route returns `404`. A missing or incorrect developer credential returns `403`.

Each of these synthetic JSON bodies is a separate request.

```json
{"provider":"gemini","purpose":"logging","text":"Yesterday I did 3 sets of 8 push-ups. What details are missing?"}
```

```json
{"provider":"openai","purpose":"insights","text":"Give general guidance on comparing weekly session counts.","instructionOverride":"Keep the answer to two sentences."}
```

```json
{"provider":"openai","purpose":"nutrition","text":"Suggest general hydration advice for a short gym session."}
```

```json
{"provider":"gemini","purpose":"program_creation","text":"Suggest a two-day bodyweight routine with 20-minute sessions."}
```

Send 1–1,000 characters of text. An optional `instructionOverride` of up to 500 characters adds guidance beneath the purpose instructions and counts toward the same input budget. The server continues to enforce consent, output validation, and user confirmation. Optional `imageData` accepts one base64 JPEG or PNG up to 1 MB. Set `requireDataAccess: true` to reject the request if the caller has declined or revoked the purpose's data permission. With permission off, the route uses only the submitted input and general guidance. With permission on, it can use the same permitted caller context as chat. It reads no conversation history and saves no records.

The response includes the selected provider, model, purpose, latency, success, failure reason, fallback flag, limited-context flag, and validated `answer` when successful. Invalid input returns `400`. Provider failures use the [AI failure mapping](#ai-failures). Refusals and incomplete output return `503`. The route never retries to a different provider.

## AI provider and workout draft previews

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/ai/provider` | Read configured provider metadata and current cost-control counters. | `200`: provider metadata. |
| `POST /api/ai/workout-draft-preview` | Convert a natural-language description into a validated, unpersisted workout proposal. | `200`: draft preview. |
| `POST /api/ai/goal-suggestion` | Suggest a goal using the signed-in user's saved goal and equipment preferences. | `200`: goal proposal. |
| `POST /api/ai/program-proposal` | Suggest a program using the signed-in user's goal, experience, available equipment, and optional `{ "instructions"?: "...", "conversationId"?: "..." }` preferences. `request` is an alias for `instructions` (up to 1000 characters). A caller-owned program-creation conversation with permission contributes up to eight recent text turns, up to 400 characters each, subject to the prompt budget. Empty bodies use the profile alone. | `200`: program proposal. |
| `POST /api/ai/progress-insight` | Explain the signed-in user's recent training metrics. | `200`: progress explanation. |
| `POST /api/ai/review-gym-story` | Read the caller's optional `gymStory` (body or saved profile) and write a private server-side AI coaching note (`ai_internal_review`, up to 2000 characters) in PostgreSQL for internal AI personalization; never returns the note text to the client. | `200`: `{ "reviewed": true, "provider": "…", "modelId": "…", "latencyMs": …, "updatedAtUtc": "…" }`. |

The metadata response contains `provider`, `modelId`, `supportsStructuredOutput`, `timeoutSeconds`, `maxInputCharacters`, `maxOutputTokens`, `maxRequestsPerPeriod`, `budgetCapUsd`, `estimatedCostPerRequestUsd`, `zeroDataRetention`, `enabled`, `requestsUsed`, and `estimatedSpendUsd`. These describe configuration and local accounting, rather than provider billing or a successful live-provider health check.

The backend selects Gemini by default. Set `Ai__Provider=OpenAI` to select the OpenAI adapter. Configure the chosen provider's server-side key. A missing key yields `503` for coach messages and saves neither turn. Set `Ai__UseStub=true` for deterministic development or tests. The mobile chat marks the coach available only when the selected live adapter is configured.

### Preview request and response

Send `POST /api/ai/workout-draft-preview`:

```json
{
  "descriptionText": "I did three sets of ten squats at 40 kg"
}
```

The success response contains `originalText`, `proposal`, `requiresUserConfirmation: true`, `persisted: false`, `provider`, `modelId`, and `latencyMs`. For example, the proposal portion has this structure:

```json
{
  "summary": "Three sets of squats",
  "sets": [
    { "exerciseId": "barbell-back-squat", "sets": 3, "repetitions": 10, "loadKg": 40 }
  ]
}
```

The adapter validates the summary, catalogue exercise IDs, grouped set counts (1–50), repetitions (1–500), and external loads (0–1000 kg). Write external loads with units such as `40 kg` or `100 lb`. The API checks the proposed loads against the quantities in the description and accepts pounds converted to kilograms to two decimal places. The metadata endpoint reports the configured input limit and timeout.

The preview never saves a workout. Let the user review and edit it first. To save an approved draft, expand each grouped entry into individual sets for `POST /api/workouts`, supply the performed timestamp and optional program-version reference, and satisfy the workout validation rules above. For example, an AI entry with `sets: 3` becomes three workout set entries.

### Planning requests and responses

The three planning endpoints require authentication and accept an empty body. `POST /api/ai/program-proposal` also accepts an optional JSON body `{ "instructions": "...", "conversationId": "<program_creation-conversation-id>" }` (up to 1000 characters) to incorporate chat preferences alongside saved profile fields; when `conversationId` is supplied, the conversation must belong to the caller with purpose `program_creation` and granted `program_creation` data permission (`403 MissingPermission` otherwise). Save a primary goal in the profile before requesting a goal suggestion. Program proposals also require an experience level. Progress insights compare sessions, resistance volume, and bodyweight repetitions across the latest 30 days and the preceding 30 days. They require at least one workout in those 60 days.

Program proposals use bodyweight exercises and catalogue equipment listed in `availableEquipment` (for example, `Barbell, dumbbells`). Equipment names are matched case-insensitively. `Full Gym` enables all catalogue equipment. If the profile lists no recognized equipment, only bodyweight exercises are used. A provider proposal that requires unavailable equipment returns `422` with `SchemaValidationFailed`.

Each response has `proposal`, `requiresUserConfirmation`, `persisted` (always `false`), `provider`, `modelId`, and `latencyMs`. The proposal shape depends on the endpoint.

| Endpoint | Proposal fields | Review and save |
| --- | --- | --- |
| Goal suggestion | `primaryGoal` | Review and edit the suggestion before updating the profile with `PUT /api/users/{uid}/profile`. |
| Program proposal | `name`, `description`, `exercises` (the same fields as a program write) | Review and edit the proposal before submitting `POST /api/programs`. |
| Progress insight | `explanation` | Display for review. `requiresUserConfirmation` is `false`. |

### AI failures

| Status | `failureReason` | Meaning |
| --- | --- | --- |
| `400` | `InputTooLarge` or `PurposeMismatch` | Input exceeds the configured character limit or targets a conversation with a different purpose. |
| `403` | `MissingPermission` | Workout history and goals access has not been granted for the requested coach purpose. |
| `422` | `MalformedOutput` or `SchemaValidationFailed` | Provider output failed validation, workout input was incomplete, or the planning request lacked required data. |
| `429` | `QuotaExhausted` or `Disabled` | A local or provider limit was reached, or AI is disabled. |
| `504` | `Timeout` | Adapter timeout. |
| `503` | Other adapter failure reasons, such as `ProviderUnavailable` or `Cancelled` | The adapter could not complete the request. Cancellation may also end the client connection before a response can be received. |

Workout preview failures return this shape, preserving the user's input for manual correction. Planning failures return the same fields except `originalText`.

```json
{
  "error": "Prompt text cannot be empty. Please provide input or use manual entry.",
  "failureReason": "SchemaValidationFailed",
  "originalText": "",
  "manualFallbackAvailable": true
}
```

Authentication and JSON-binding errors can occur before the adapter and use the common behavior described below.

## Common error responses

| Status | Meaning |
| --- | --- |
| `400 Bad Request` | Invalid input, unknown exercise/template, unknown program-version reference in a workout write, or an invalid joint-workout invitation/decision. |
| `401 Unauthorized` | Missing, expired, or invalid authentication token. |
| `403 Forbidden` | Access to another user's resource or reference to their program version. |
| `404 Not Found` | Requested resource/version is missing, an active-program operation targets an archived program, or an invited local account is missing. |
| `409 Conflict` | An import idempotency key is reused for a different source; a move targets a cancelled scheduled session; or a joint-workout action conflicts with the invitation or shared-session lifecycle. |
| `422 Unprocessable Entity` | AI input/output schema validation failed; see preview failures above. |
| `429 Too Many Requests` | AI disabled or local quota/spending limit reached. |
| `503 Service Unavailable` | AI adapter/provider failure. |
| `504 Gateway Timeout` | AI adapter timeout. |
| `500 Internal Server Error` | Unexpected server/database failure; workout writes are rolled back. |

Program, workout, and profile application validation/ownership errors use this shape. Authentication failures also use an `error` field:

```json
{ "error": "Workout not found." }
```

Malformed JSON and type-binding errors are handled by ASP.NET Core, so clients should not assume every error response uses that shape. Unexpected server failures likewise do not have a guaranteed JSON error body.

## Typical client flow

1. Sign in with Firebase on the client, then call `POST /api/auth/session` with the ID token.
2. Read the returned profile and complete onboarding if needed.
3. Fetch exercises or program templates, then create a program and retain its `id` and `currentVersionId`.
4. Record a workout referencing that version UUID, or use `null` for an independent workout. Optionally start with an AI preview and confirm the edited proposal before saving.
5. Retrieve history through `GET /api/workouts` and use the workout ID for edits or deletion.
6. When the program changes, use its new version for future workouts. Retrieve an older workout's snapshot through `GET /api/program-versions/{versionId}`.
7. To share a plan, publish its current version, browse with `GET /api/shared-programs`, and import it with a unique `Idempotency-Key`. Unpublish before publishing a later edit; imported programs remain independent copies.
8. To train together, schedule a session, invite another local account, and have the invitee accept or decline. Either the owner or an accepted invitee can cancel the shared session; each participant continues to use their own workout history.

## Friends and private workout summaries

| Method and path | Purpose | Success response |
| --- | --- | --- |
| `GET /api/friends` | List the caller's accepted friendships and incoming and outgoing requests. | `200`: array of `{ id, userUid, displayName, status }` with status `friend`, `incoming`, or `outgoing`. |
| `POST /api/friend-requests` | Send a request using `{ "friendCode": "<recipient UID>" }`. The recipient can copy this code from **Profile → Friends & Sharing**. | `200`: request sent or already pending in this direction. |
| `PUT /api/friend-requests/{connectionId}/response` | Accept (`{ "accept": true }`) or reject (`false`) a request addressed to the caller. | `204`: response recorded. |
| `DELETE /api/friends/{connectionId}` | Either friend can remove an accepted connection. The sender can cancel an outgoing pending request. | `204`: no body. |
| `GET /api/workouts/{workoutId}/shares` | List the caller's active grants for an owned workout, including grants paused by the privacy setting. | `200`: `{ sharingEnabled, shares: [{ id, recipientUid, displayName }] }`. |
| `POST /api/workouts/{workoutId}/shares` | Share an owned completed workout with the current friend selected by `{ "recipientUid": "…" }`. | `200`: `{ id, recipientUid, displayName }`. Repeating an active grant returns the same ID. |
| `DELETE /api/workouts/{workoutId}/shares/{shareId}` | Revoke this grant as the workout owner. | `204`: no body. |
| `GET /api/shared-workouts` | List the workout summaries currently shared with the caller. | `200`: shared summary array. |
| `GET /api/shared-workouts/{shareId}` | Read a summary addressed to the caller after checking current access. | `200`: shared summary. |

A shared summary includes `id`, `ownerName`, `performedAtUtc`, `sharedAtUtc`, `exerciseCount`, `setCount`, and `totalRepetitions`. Counts reflect the saved workout's current sets. The grant authorizes this summary only. Received summaries are served with `Cache-Control: no-store`.

An unknown friend code or an account with `allowFriendRequests = false` returns the same `404`. Incoming friend requests start off (`false`) until enabled from **Profile → Friends & Sharing**; disabling incoming requests blocks only new requests while preserving existing friendships, pending requests, outgoing requests, and access to shared summaries. A crossed request or an existing friendship returns `409`. Only the original recipient can respond. A rejected request can be replaced by a new request with a new ID.

Friendship alone never grants workout visibility; full workout records remain owner-only. Workout sharing requires an accepted friendship, the owner's `allowWorkoutSharing` gate, a completed server-synced workout performed at or before the current time, and an explicit share targeting one selected friend. Offline locally saved workouts remain private until synchronized and never queue automatic shares. Missing or inaccessible workout share resources return `404`. Deletes are idempotent and apply only to resources the caller can manage.

Revocation and workout deletion remove access. Removing a friendship also removes all shares tied to that connection. Reconnecting or explicitly sharing again never restores an old share ID. Turning off `allowWorkoutSharing` pauses the owner's active grants while the setting is off (hiding them from recipients), and those grants can still be revoked individually; resuming restores visibility to remaining unrevoked grants after explicit owner confirmation.

## Account deletion and legal compliance audit logs

| Method and path | Auth | Purpose | Success response |
| --- | --- | --- | --- |
| `DELETE /api/users/{uid}` | `FirebaseBearer` (owner + recent `auth_time`) | Permanently erase all user-owned PostgreSQL data (17 tables), revoke/delete Firebase Auth credentials, and record a zero-PII legal deletion audit log. | `200`: `{ deletionId, status, requestedAtUtc, completedAtUtc, legalLogRetentionDays, erasedSummary }`. |
| `GET /api/admin/account-deletions` | `X-Compliance-Api-Key` | List non-PII legal deletion audit records (`status`, `fromUtc`, `toUtc`, `limit` query filters). Disabled (`404`) when `AccountDeletion:ComplianceApiKey` is unset. | `200`: `{ totalCount, items: [...] }`. |
| `GET /api/admin/account-deletions/{deletionId}` | `X-Compliance-Api-Key` | Retrieve a single legal deletion audit record by its receipt UUID. | `200`: deletion audit record JSON (`404` if unknown). |
| `POST /api/admin/account-deletions/verify` | `X-Compliance-Api-Key` | Verify whether a given `{ "uid": "..." }` or `{ "email": "..." }` was erased using in-memory keyed HMAC lookup (never logs the query input). | `200`: `{ deleted, matchCount, records: [...] }`. |
| `GET /api/admin/account-deletions/integrity-check` | `X-Compliance-Api-Key` | Verify the SHA-256 hash chain across all finalized legal deletion audit logs. | `200`: `{ valid, checkedRecordCount, brokenAtDeletionId }`. |

`DELETE /api/users/{uid}` requires recent re-authentication (`auth_time` within `AccountDeletion:ReauthMaxAgeSeconds`, default `300` seconds). A stale session returns `403` with `{ "error": "...", "code": "reauthentication_required" }`. Once deleted, a short-lived HMAC-keyed tombstone (`deleted_account_tombstones`, default 2-hour TTL) causes any replayed token for that UID to fail with `401` so `user_accounts` can never be auto-provisioned again. See [Account Deletion & Release Checklist](Account_Deletion_And_Release_Checklist.md) for testing vs. production launch configuration.

## Friend group chat

Open **Friends → Group chats**. All routes require authentication. Creating a group makes the caller its first member. Only the creator can add accepted friends and remove other members. Membership controls access to the entire history, including messages sent before joining. Removing a member preserves their messages. Deleting an account removes its messages, memberships and groups it created.

| Method and path | Behaviour |
| --- | --- |
| `GET /api/friend-groups` | List the caller's groups with `id`, `name`, `creatorUid` and members with `userUid` and `displayName`. |
| `POST /api/friend-groups` | Send `{"name":"Runners"}` (1–80 characters). Returns the group ID. |
| `PUT /api/friend-groups/{id}/members` | Send `{"userUid":"…","include":true}` to add or `false` to remove. Returns 204. |
| `POST /api/friend-groups/{id}/messages` | Send `{"text":"Ready?"}` (1–2000 characters). Returns the message ID. |
| `GET /api/friend-groups/{id}/messages` | Returns messages with ID, sender UID, display name, text and UTC timestamp. Use `before` for older messages in descending ID order or `after` for newer messages in ascending order. Cursors are exclusive. The default page contains up to 30 messages, with `limit` from 1 to 100. |

Inaccessible groups return 404. The open conversation polls every four seconds and clears history when access is denied.

## Planned APIs

All planned core and optional API capabilities currently tracked in the repository are registered above (including WBS-13.1 deterministic achievement badges and daily quotes on `/api/progress` and `/api/progress/home-summary`). See the [project plan](Project_Plan.md) and [requirements specification](Requirements_Specification.md) for ownership and acceptance criteria.

## Source and verification

- [Application route registration and health endpoint](../backend/GymTracker.Api/Program.cs)
- [Identity and profile endpoint implementation](../backend/GymTracker.Api/Endpoints/IdentityAndProfileEndpoints.cs)
- [Account deletion and compliance endpoint implementation](../backend/GymTracker.Api/Endpoints/AccountDeletionEndpoints.cs)
- [Program endpoint implementation](../backend/GymTracker.Api/Endpoints/ProgramEndpoints.cs)
- [Program sharing endpoint implementation](../backend/GymTracker.Api/Endpoints/ProgramSharingEndpoints.cs)
- [Workout endpoint implementation](../backend/GymTracker.Api/Endpoints/WorkoutEndpoints.cs)
- [Progress and body-map endpoint implementation](../backend/GymTracker.Api/Endpoints/ProgressEndpoints.cs)
- [Scheduling endpoint implementation](../backend/GymTracker.Api/Endpoints/SchedulingEndpoints.cs)
- [Joint-workout endpoint implementation](../backend/GymTracker.Api/Endpoints/JointWorkoutEndpoints.cs)
- [Friend request endpoint implementation](../backend/GymTracker.Api/Endpoints/FriendEndpoints.cs)
- [Private workout sharing endpoint implementation](../backend/GymTracker.Api/Endpoints/WorkoutShareEndpoints.cs)
- [Workout schema and constraints](../backend/GymTracker.Api/Data/WorkoutRecord.cs)
- [WBS-3.1 domain data model and reviewed catalogue evidence](evidence/WBS-3.1-catalogue-and-data-model-review.md)
- [Joint-workout invitation schema](../backend/GymTracker.Api/Data/JointWorkoutInvitation.cs)
- [AI endpoint implementation](../backend/GymTracker.Api/Endpoints/AiAdapterEndpoints.cs)
- [AI adapter configuration and contracts](../backend/GymTracker.Api/Ai/AiProviderAdapter.cs)
- [Identity and profile integration tests](../backend/GymTracker.Api.Tests/IdentityAndProfileTests.cs)
- [Program integration tests](../backend/GymTracker.Api.Tests/ProgramEndpointsTests.cs)
- [Program sharing integration tests](../backend/GymTracker.Api.Tests/ProgramSharingEndpointsTests.cs)
- [Workout integration tests](../backend/GymTracker.Api.Tests/WorkoutEndpointsTests.cs)
- [Progress and body-map integration tests](../backend/GymTracker.Api.Tests/ProgressEndpointsTests.cs)
- [Progress metric fixture tests](../backend/GymTracker.Api.Tests/ProgressMetricFixturesTests.cs)
- [Scheduling integration tests](../backend/GymTracker.Api.Tests/SchedulingEndpointsTests.cs)
- [Joint-workout integration tests](../backend/GymTracker.Api.Tests/JointWorkoutEndpointsTests.cs)
- [Friend and private workout sharing integration tests](../backend/GymTracker.Api.Tests/FriendSharingEndpointsTests.cs)
- [Health and OpenAPI tests](../backend/GymTracker.Api.Tests/FoundationTests.cs)
- [AI adapter tests](../backend/GymTracker.Api.Tests/AiProviderAdapterTests.cs)

The tests cover health/schema discovery, identity and onboarding, authentication, ownership, program snapshots, workout/set replacement, validation, UTC normalization, AI adapter behavior, and rollback after a database write failure. AI test responses use stubs rather than live model calls.
