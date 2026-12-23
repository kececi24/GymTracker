# WBS-11.9 Final defect fixes and regression

## Goal & WBS / Issue reference

Resolve the low-severity UI defects recorded during whole-product integration,
lock them in with regression coverage, and re-run the affected cases without
adding features.

- WBS activity: `WBS-11.9` in `docs/Project_Plan.md`
- Requirements: NFR-06, NFR-08; T-11 regression
- Branch: `feat/WBS-11.9`, rebased onto `main` (`aa1e026`) after the WBS-11.5
  merge (PR #83); the dependency order in the project network places 11.9
  after 11.5.

## Scope & Non-goals

In scope:

- Verify the `'_dependents.isEmpty'` debug crash recorded by WBS-11.4
  (`mobile/lib/features/workouts/workout_screen.dart` flows) and confirm it no
  longer reproduces.
- Extend `mobile/test/workout_logging_disposal_test.dart` with the reported
  condition (soft keyboard visible at dismissal) for the set editor, the rename
  dialog and the program editor.
- Audit controller ownership across `mobile/lib` for the same disposal pattern.
- Re-run the mobile regression suite and record `docs/evidence/WBS-11.9-final-defect-fixes.md`.

Non-goals:

- New features, schema/migration changes, backend contract changes.
- Replacing the per-feature suites or re-running the live emulator walkthrough
  that WBS-11.4 already recorded.

## Architecture & Key Decisions

- Root cause of the recorded crash: `showWorkoutSetEditor` created its
  `TextEditingController`s in a plain function and disposed them after
  `await showModalBottomSheet(...)` returned, i.e. while the sheet route was
  still animating out. Elements still depending on the removed subtree tripped
  `InheritedElement.debugDeactivated`'s `assert(_dependents.isEmpty)`.
- The fix already on `main` (`56fa528`, WBS-7.3 hardening) moves the controllers
  into `State` objects (`_WorkoutSetEditorSheet`, `_ProgramEditorSheet`,
  `_RenameWorkoutDialog`), so `dispose()` runs when the route's elements are
  actually unmounted.
- Regression gap: the existing disposal tests never modelled the Android soft
  keyboard. The new cases set `tester.view.viewInsets` before dismissing, which
  is the exact reported condition, and step frame-by-frame through the exit
  animation asserting that no framework exception is raised.
- Ownership audit rule: every `TextEditingController` in `mobile/lib` must be
  created and disposed by a `State` (or a provider-managed object), never by the
  caller of a modal route.

## Discoveries & Blockers

- Preflight 2026-12-15: Flutter 3.47.2 / Dart 3.13.2 available; the Android SDK
  and two AVDs exist, but no device/emulator is running and the `Medium_Phone`
  AVD used by WBS-11.4 is not present, so a live emulator re-run is not possible
  in this environment today.
- The .NET SDK is absent on this host, so the backend `dotnet test` regression
  cannot be re-run locally; it stays covered by the CI `backend` job
  (WBS-11.6/WBS-11.10 evidence).
- The reported crash does not reproduce on current code: the set editor, rename
  dialog and program editor all dismiss cleanly with keyboard insets present.
- The earlier local fix for `whole_product_integration_test.dart` selectors was
  superseded by the WBS-11.5 merge (PR #83) and dropped during the rebase; the
  backend `ConnectAsync` privacy fix is likewise already covered by `main`, so
  that commit was skipped.

## Validation Plan & Evidence

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test test/workout_logging_disposal_test.dart
flutter test
```

Result: format 0 changed, analyzer clean, disposal suite 5/5, full suite 129/129.

Evidence: `docs/evidence/WBS-11.9-final-defect-fixes.md`.

## Remaining Work

- [x] Confirm the recorded `'_dependents.isEmpty'` crash is resolved.
- [x] Add keyboard-visible regression cases for the three affected flows.
- [x] Audit `TextEditingController` ownership across `mobile/lib`.
- [x] Record evidence and update `current_plan.md`.
- [ ] Optional: repeat the three flows on a physical phone or the `Medium_Phone`
      AVD with the real IME once a device is available.
- [ ] Optional: backend `dotnet test` re-run on a host with the .NET 10 SDK.
