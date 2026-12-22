# WBS-15.2 Joint-workout UI and reminders

## Goal & WBS / Issue reference

Finish the organizer, status, cancellation, and reminder flows for joint
workouts.

- WBS activity: `WBS-15.2` (T-15, optional); issue #111, parent #38
- Branch: `feat/wbs-15-2-joint-workout-ui`, from `main` (`44b502f`)

## Scope & Non-goals

In scope: Plan screens, reminder dispatch, and small additions to the
joint-workout API. Home accept/decline keeps its current behavior.

Non-goals: leaving a session without cancelling it, re-inviting someone who
declined, inviting people who are not friends, and sharing workout logs.

## Architecture & Key Decisions

- Each accepted invitee is reminded separately, using their own reminder switch
  and default lead time. The session's lead time is the owner's choice.
- `joint_workout_invitations.reminded_for_start_at_utc` stores the start time the
  invitee was last reminded about. A moved session no longer matches, so the
  scheduling endpoints do not need to reset it.
- Invitations now include the other person's name, the program name, and whether
  the owner finished the session, so the app does not need extra lookups.
- A completed session returns `409` for new invitations, responses, and joint
  cancellation. Before this, an accepted invitee could mark a finished session
  as cancelled.
- `JointWorkoutsController` is separate from `PlanController`. If invitations
  fail to load, the calendar still works.
- Accepting an invitation, from Plan or Home, registers the device for
  reminders. Before this, only scheduling a workout did.

## Discoveries & Blockers

- No .NET SDK on this host. Backend checks ran in the `dotnet/sdk:10.0` container
  against a disposable `postgres:17` container.
- The invitation API accepts any existing account UID, not only friends. The app
  offers friends only.
- PR #135 also edits `JointWorkoutEndpoints.cs` and adds a migration. Whichever
  merges second must recheck the EF model snapshot.

## Validation Plan & Evidence

2026-12-22:

- `dotnet format whitespace --verify-no-changes` passed; `dotnet test` 397/397.
- `has-pending-model-changes` clean. Migration applied, rolled back one step,
  re-applied, rolled back to `0`, and re-applied.
- `dart format` 0 changed, `flutter analyze` clean, `flutter test` 253/253
  (four shards), 12 of them new.
- Not run: live FCM delivery, emulator or device, live API with the app.

## Remaining Work

- [ ] Team review of the PR against `main`.
- [ ] Two-account run on devices with live FCM.
