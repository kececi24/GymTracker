# WBS-11.3 security and AI hardening evidence

| Field | Value |
| --- | --- |
| Date | 2026-12-10 |
| WBS activity | WBS-11.3 (issue #43) |
| Branch | `feat/wbs-11-3-security-ai-hardening` |
| Base commit | `b04f021` (`main`, after WBS-8.4, WBS-9.1/9.2 and WBS-11.1) |
| Recorded tree | Working tree of the branch; the changes are not committed yet |
| SDK | .NET SDK `10.0.302` |
| Database | Disposable PostgreSQL `17.12` container `gymtracker-wbs113-testdb` on `127.0.0.1:5432` |
| Host | Windows, PowerShell 5.1 |

## Scope

WBS-11.3 requires adversarial AI inputs and ownership/friendship checks to pass on
all integrated endpoints. The campaign reused the WBS-11.1 PostgreSQL fixture
(`PostgresApiFactory`, `PostgresApiCollection`, `CreateAuthenticatedClient`,
`CreateFirebaseJwt`) and added two suites instead of new infrastructure.

## Added coverage

### `AuthorizationNegativeMatrixTests` — 22 cases

Table-driven anonymous checks (15 route rows) for routes that previously had no
`401` assertion:

`GET /api/exercises`, `GET /api/program-templates`,
`GET /api/scheduled-sessions`, `PUT /api/users/{uid}/onboarding`,
`GET /api/progress`, `GET /api/progress/muscles/current-week`,
`GET|PUT|DELETE /api/progress/photos/...`, all five
`/api/coach/conversations` routes, and
`GET /api/devices/reminders/available`.

Cross-account facts:

| Case | Expected result |
| --- | --- |
| Schedule or move a session with another owner's program version | `403` |
| Schedule or move with an unknown program version | `400` |
| Link a workout to another owner's scheduled session (create and update) | `403`, session stays incomplete |
| Read, list, or write another owner's coach conversation | `404`, list remains empty |
| Delete another owner's transformation photo | `404`, owner photo survives |
| Create a separate photo for the same pose/slot as another user | `200`, records stay isolated |
| Read, update, or archive an archived program | `404`; version lookups stay `200` |
| Invite a user to a missing scheduled session | `404` |
| List scheduled sessions for a range | Only the caller's sessions; reversed range `400` |

### `AdversarialAiInputTests` — 11 cases

| Case | Expected result |
| --- | --- |
| Call `GET /api/ai/provider` anonymously | `401` |
| Goal, program, and gym-story prompts for two onboarded accounts | Each provider request carries only the caller's `UserUid` and no `A_` marker from the other account |
| Prompt injection in workout text | Text is forwarded as data; proposal is unpersisted, requires confirmation, no workout created |
| Oversized, blank, or wrongly typed workout input | `422 InputTooLarge` / `422 SchemaValidationFailed` / `400`; no persistence |
| Provider output with unknown member, numeric string, null summary, or 51 sets in one entry | `422`; no persistence |
| Provider proposal exceeding the 1500-set budget | `422`; no persistence |
| Provider summary containing `<script>` and SQL | Returned unchanged as inert JSON, `persisted: false`, table still responds |
| Gym-story review output containing an internal review | Only `latencyMs`, `modelId`, `provider`, `reviewed`, `updatedAtUtc` returned; body-supplied `uid` ignored; victim profile unchanged |

## Defects found and fixed

1. **Scheduling returned `400` for another owner's program version.** Both create
   and move merged "unknown" and "foreign" into one `BadRequest`, contradicting
   `docs/API_Reference.md` (unknown `400`, foreign `403`) and the workout
   endpoints. `SchedulingEndpoints` now looks up the version owner, returns `400`
   for a missing version and `403` for a foreign one on both paths. The API
   reference records the explicit statuses.
2. **AI structured output accepted numeric strings.** The pipeline used
   `JsonSerializerDefaults.Web`, which enables `AllowReadingFromString`, so a
   provider `"sets":"1"` passed schema validation. `AiStructuredOutputPipeline`
   now sets `JsonNumberHandling.Strict` in addition to its existing
   `UnmappedMemberHandling.Disallow`; the adversarial theory asserts both
   unknown-member and numeric-string rejection.

No authorization bypass was found in friends, shares, workouts, programs, photos,
coach conversations, or AI identity scoping. Two behaviours were audited and kept:

- A foreign coach conversation is reported as `404` (resource hidden) rather than
  `403`; the caller learns nothing about another user's conversation.
- Device registration may reassign a row when the same physical `deviceId` signs
  in with another account; this is the documented account-switch/reinstall path,
  while deletion remains owner-scoped.

## Commands and outcomes

```powershell
dotnet format whitespace GymTracker.slnx --verify-no-changes
# exit code 0

dotnet test GymTracker.slnx
# Passed! - Failed: 0, Passed: 233, Skipped: 0, Total: 233, Duration: 29 s
```

Focused runs:

```text
AuthorizationNegativeMatrixTests: 22 passed, 0 failed
AdversarialAiInputTests:           11 passed, 0 failed
```

The suite grew from 200 to 233 backend tests. The full run executed against the
disposable PostgreSQL 17 container; the container is removed after the campaign.

## Limitations

- No mobile code changed; the Flutter format/analyze/test commands were not
  repeated for this backend-only activity.
- WBS-11.4 whole-product integration, WBS-11.6 regression evidence, and WBS-11.7
  performance remain separate activities.
- The WBS-10.4 restore comparison was re-run on 2026-12-10 for the tree that now
  includes the friend/share tables: `PASS`, with the seed exercising accepted and
  pending friendships plus active and revoked shares. WBS-10.4 evidence records
  the re-run; the Trivy scans still need a final release-time repeat.
