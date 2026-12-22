# WBS-16.2 Public workout-plan sharing UI

## Goal & WBS / Issue reference

Let owners publish and unpublish programs, and let signed-in users browse,
preview, and import public plans from the Workout Library.

- WBS activity: `WBS-16.2` (T-16, optional); issue #112, parent #38
- Branch: `feat/wbs-16-2-public-plan-sharing`, from `main` (`44b502f`)

## Scope & Non-goals

In scope: `mobile/`, on the contract in `docs/API_Reference.md` ("Published
programs and imports"), plus an optional `versionId` on the publication
endpoint, added after review.

Non-goals: server schema changes, private workout-summary sharing, built-in
templates, and the blocking work in PR #135.

## Architecture & Key Decisions

- `SharedProgramRepository` (domain) and `ApiSharedProgramRepository` (data) are
  separate from the library repository. The models hold only public fields.
- Program responses do not say whether a program is public. The app reads
  `GET /api/shared-programs/{id}` for an owned program: `200` is public and
  `404` is private. It reads this back after every change, so a lost response
  does not leave a wrong status on screen.
- Private edits are detected by comparing the public copy with the latest saved
  version.
- Publishing and updating send the previewed `versionId`. The server pins it in
  one transaction, or returns `409` and keeps the existing publication if the
  program changed since the preview. The app then shows the newer version for
  review. Requests without `versionId` behave as before.
- `ensureCommunityTerms` runs before publishing, because the server returns
  `428` until the owner accepts the terms.
- One import keeps its idempotency key per account and source plan until it
  succeeds. The key is stored in `pending_program_imports` (local schema 4)
  before the request is sent, so a retry after an app restart is replayed.
- Custom exercises are named and block publishing. The server's reason is shown
  for any other refusal.

## Discoveries & Blockers

- No .NET SDK on this host. Backend checks ran in the `dotnet/sdk:10.0` container
  against a disposable `postgres:17` container.
- PR #131 also raises the local database to schema 4. Whichever merges second
  must move its table to schema 5.
- `device_push_service_test.dart` failed once in a full run on the untouched
  baseline and passed when run alone.

## Validation Plan & Evidence

- `mobile/test/public_plan_sharing_test.dart` runs the real repository against an
  in-memory server that follows the documented contract. It covers two accounts,
  paging, retry-safe import, plans unpublished mid-flow, custom exercises, lost
  responses, a failed update, an edit on another device, community terms, an app
  restart, and 200% text on a 320 dp screen.
- 2026-12-22: `dart format` 0 changed, `flutter analyze` clean, `flutter test`
  252/252 passed (three shards), 11 of them new.
- After review and merging `main` (`b70ba0d`): `flutter test` 265/265 (two
  shards), `dotnet test` 415/415, formatting and analysis clean, no pending
  model changes.
- Not run: emulator or device, live API.

## Remaining Work

- [ ] Team review of the PR against `main`.
- [ ] Walk through the flow with two accounts on an emulator against a live API.
