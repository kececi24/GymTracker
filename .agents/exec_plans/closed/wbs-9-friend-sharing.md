# Friends and private workout sharing

## Goal and issues

Complete WBS-9.1 (#55) and WBS-9.2 (#57) for friend requests, an inbox, and private workout-summary sharing and revocation.

## Scope

Add authenticated backend endpoints and storage, connect Profile and workout history to the Flutter flows, and document the API.

## Architecture and decisions

Reuse the existing privacy switches. Resolve new requests by account code, show connections and received summaries from Profile, and manage sharing from a saved workout. Check the recipient, current friendship, owner preference, and share status on each summary read.

## Discoveries and blockers

The canonical Project checkout started on clean main at `92e8b03`. The API, tests, and migration are in `1da4fc3` on `feat/wbs-9-1-9-2-friend-sharing`.

## Validation plan and evidence

- `dotnet test GymTracker.slnx --no-restore` passed all 200 tests with PostgreSQL 17.
- `dotnet format whitespace GymTracker.slnx --verify-no-changes --no-restore` passed.
- `dotnet ef migrations has-pending-model-changes` passed. The new migration applied, rolled back to `20261209131232_GymStoryAndAiContext`, and reapplied.
- `dart format --output=none --set-exit-if-changed lib test` and `flutter analyze --no-pub` passed with Flutter 3.47.9.
- `flutter test --no-pub --reporter expanded` passed all 49 tests, including the two-account widget flow.

## Outcome

Implemented and verified the API and Flutter flows for both issues on the combined branch.
