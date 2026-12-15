# WBS-11.9 Final defect fixes and regression

## Summary

WBS-11.9 closes the last low-severity defect recorded during whole-product
integration (WBS-11.4) and re-runs the affected cases with coverage for the
condition that triggered it. No product behavior changed in this activity; the
crash fix itself landed earlier in `56fa528` (WBS-7.3 hardening), so this
evidence verifies the fix, adds the missing regression cases, and audits the
same pattern across the client.

- Owner: Ahmet Abalı
- Branch: `feat/WBS-11.9`, rebased onto `main` (`aa1e026`) after WBS-11.5 was
  merged as PR #83
- Date: 2026-12-15
- Environment: Flutter 3.47.2, Dart 3.13.2, Linux; Docker 29.9.2 / Compose 5.6.1

## Defect

Recorded by [WBS-11.4](WBS-11.4-whole-product-integration.md): closing the
`Create Program` sheet or the set editor while the Android soft keyboard was
still visible raised Flutter's debug-mode
`'_dependents.isEmpty': is not true` assertion (`InheritedElement.debugDeactivated`).
Local SQLite draft persistence prevented data loss, so the severity stayed low.

## Root cause and fix

`showWorkoutSetEditor` built its content with a `StatefulBuilder` while the
`TextEditingController` instances were created in the surrounding function and
disposed after `await showModalBottomSheet(...)` returned. The future completes
when the route is popped, but the sheet's elements stay mounted through the
reverse transition, so dependents were still registered when the controllers
were torn down.

`56fa528` moved controller ownership into `State` objects:

- `_WorkoutSetEditorSheet` (`mobile/lib/features/workouts/workout_move_card.dart`)
- `_ProgramEditorSheet` and `_RenameWorkoutDialog`
  (`mobile/lib/features/workouts/workout_screen.dart`)

`dispose()` now runs with the route's own element teardown, after the exit
animation, which removes the assertion path. The same commit added
`mobile/test/workout_logging_disposal_test.dart` with frame-by-frame exit
animation checks.

## Work done in WBS-11.9

1. Reproduced the recorded conditions against current code: set editor, rename
   dialog and program editor dismissed with `tester.view.viewInsets`
   simulating the open keyboard. No assertion occurs.
2. Added the two missing regression cases to
   `mobile/test/workout_logging_disposal_test.dart`:
   - `showWorkoutSetEditor closes cleanly while the soft keyboard is visible`
   - `rename dialog and program editor close cleanly while the soft keyboard is visible`
     (renames with insets active, then dismisses the program sheet through the
     modal barrier with insets active).
3. Audited controller ownership in `mobile/lib`: every `TextEditingController`
   is now created and disposed by a `State` (workout screen, program editor,
   rename dialog, set editor, profile edit sheet, progress set editor, coach
   chat). No remaining instance follows the caller-dispose pattern.
4. Re-ran the affected suites (below).

## Verification

| Check | Result |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | PASS — 0 changed |
| `flutter analyze` | PASS — no issues |
| `flutter test test/workout_logging_disposal_test.dart` | PASS — 5/5 (2 new keyboard-visible cases) |
| `flutter test` (full mobile suite) | PASS — 129/129 |
| Controller ownership audit (`grep` over `mobile/lib`) | PASS — all owned by `State` |

The two new cases step through the exit animation frame by frame and fail on
any framework exception, so they pin the reported condition even though the
original caller-dispose code path is gone.

## Limitations

- No Android device or emulator was running on this host during WBS-11.9 (the
  `Medium_Phone` AVD used by WBS-11.4 is not present), so the flows were not
  re-walked with a real IME. The widget tests model the keyboard through
  `viewInsets`, which is the condition described in the WBS-11.4 record; a
  physical-phone pass remains optional before final release sign-off.
- The .NET SDK is absent on this host, so `dotnet test` was not re-run locally;
  backend regression stays with the CI `backend` job (WBS-11.6/WBS-11.10).
- `main` is green on the mobile suite after the WBS-11.5 merge (PR #83). The
  earlier local fix for the `whole_product_integration_test.dart` selectors was
  superseded by that merge and is not part of this branch.

## Acceptance decision

The recorded low-severity defect is resolved, the affected flows are covered by
regression tests under the reported keyboard condition, and the client suite is
129/129 green on the rebased branch. No new features were added. The two
limitations above are environmental and do not block the activity.
