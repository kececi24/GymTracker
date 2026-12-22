# WBS-16.2 Public workout-plan sharing UI

## Goal & WBS / Issue reference

Let owners publish and unpublish programs, and let signed-in users browse,
preview, and import public plans from the Workout Library.

- WBS activity: `WBS-16.2` (T-16, optional); issue #112, parent #38
- Branch: `feat/wbs-16-2-public-plan-sharing`, from `main` (`44b502f`)

## Scope & Non-goals

In scope: `mobile/` only, on the existing contract in
`docs/API_Reference.md` ("Published programs and imports").

Non-goals: backend or schema changes, private workout-summary sharing, built-in
templates, and the community terms and blocking work in PR #135.

## Architecture & Key Decisions

- `SharedProgramRepository` (domain) and `ApiSharedProgramRepository` (data) are
  separate from the library repository. The models hold only public fields.
- Program responses do not say whether a program is public. The app reads
  `GET /api/shared-programs/{id}` for an owned program: `200` is public and
  `404` is private. It reads this back after every change, so a lost response
  does not leave a wrong status on screen.
- Private edits are detected by comparing the public copy with the latest saved
  version. "Update public version" unpublishes and publishes again because the
  API keeps the pinned version on a repeated publish. If the second step fails,
  the screen says the plan is now private.
- One import keeps its idempotency key per account and source plan until it
  succeeds, including after leaving the preview. Keys are in memory only, so
  restarting the app between a lost response and a retry can create a second
  copy.
- Custom exercises are named and block publishing. The server's reason is shown
  for any other refusal.

## Discoveries & Blockers

- No .NET SDK on this host. No backend files changed, and CI runs the backend
  suite.
- PR #135 will return `428` on publish until community terms are accepted. This
  branch shows the server message. After #135 merges, call its
  `ensureCommunityTerms` before publishing.
- `device_push_service_test.dart` failed once in a full run on the untouched
  baseline and passed when run alone.

## Validation Plan & Evidence

- `mobile/test/public_plan_sharing_test.dart` runs the real repository against an
  in-memory server that follows the documented contract. It covers two accounts,
  paging, retry-safe import, plans unpublished mid-flow, custom exercises, lost
  responses, a half-finished update, and 200% text on a 320 dp screen.
- 2026-12-22: `dart format` 0 changed, `flutter analyze` clean, `flutter test`
  252/252 passed (three shards), 11 of them new.
- Not run: backend tests, emulator or device, live API.

## Remaining Work

- [ ] Team review of the PR against `main`.
- [ ] Walk through the flow with two accounts on an emulator against a live API.
- [ ] Add the community terms prompt after PR #135 merges.
