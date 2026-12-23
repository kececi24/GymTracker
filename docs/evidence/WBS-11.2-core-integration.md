# Core integration and regression evidence

[WBS-11.2 (#41)](https://github.com/kececi24/GymTracker/issues/41) · [WBS-11.6 (#27)](https://github.com/kececi24/GymTracker/issues/27)

## Failure scenarios

| Scenario | Automated verification |
| --- | --- |
| Duplicate workout replay | The same client operation ID returns the original result and creates only one record, including when requests overlap. [Workout endpoint tests](../../backend/GymTracker.Api.Tests/WorkoutEndpointsTests.cs) |
| Restart with pending writes | Closing and reopening the SQLite file preserves the saved draft and queued operation. Reconnection sends the original operation ID, and the other account's queue remains isolated. [Flutter sync tests](../../mobile/test/workout_sync_service_test.dart) |
| Offline overwrite | The client replays queued edits in order on reconnect. The PostgreSQL API test confirms that replaying an earlier operation after a later edit leaves the later edit in storage. [Flutter sync tests](../../mobile/test/workout_sync_service_test.dart) · [Workout endpoint tests](../../backend/GymTracker.Api.Tests/WorkoutEndpointsTests.cs) |
| Cancelled reminder | The owner cancels a due session through the scheduling endpoint during OAuth refresh. The dispatch job skips the FCM send and leaves the delivery timestamp empty. [Reminder dispatch tests](../../backend/GymTracker.Api.Tests/FcmReminderDispatchTests.cs) |

## Local run on 8 December 2026

- Tested code revision `787d60ee9803713efc9589c51485a8bc1c26f6c6` on Windows, with .NET SDK 10.0.404, PostgreSQL 17.11, Flutter 3.47.9, and Dart 3.13.7.
- The backend suite passed **146 of 146** tests, with zero failures or skips. The test fixture used the deterministic AI adapter and a fake FCM transport.
- Backend whitespace verification passed. EF Core reported no pending model changes. The full migration rollback and reapplication passed against a disposable database.
- The mobile suite passed **37 of 37** tests. Locked dependency restore, Dart formatting verification, and Flutter analysis also passed.

## Reproduce and record the integrated run

Use the repository's [local setup and verification commands](../../CONTRIBUTING.md#5-ci-checks-and-local-verification). For the backend, collect the TRX from `dotnet test GymTracker.slnx --configuration Release --no-restore --logger "trx;LogFileName=backend-regressions.trx"`. For the mobile check, run `flutter test` from `mobile/`.

The [CI workflow](../../.github/workflows/ci.yml) uploads the TRX and run metadata as `backend-regression-evidence-<run-id>-<attempt>`. The metadata identifies the tested commit, environment, AI test provider, test outcome, migration outcome, and run link. For #27, repeat the full run after whole-product integration and security hardening. Link the run in #27 and link any failures to a passing rerun or a follow-up issue.
