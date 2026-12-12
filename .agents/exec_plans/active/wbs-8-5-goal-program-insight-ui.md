# WBS-8.5 goal, program, and insight UI

## Goal & WBS / Issue reference

Complete the missing client review screens for WBS-8.5 so all three AI planning
proposals have a manual, confirmation-first UI. The program proposal review
already exists; this workstream adds the editable AI goal suggestion and the
read-only progress insight.

- WBS activity: `WBS-8.5` in `docs/Project_Plan.md`
- Requirements: FR-37, FR-38, FR-41–FR-44; NFR-04, NFR-06
- API contracts: `docs/API_Reference.md` (Planning requests and responses)

## Scope & Non-goals

In scope:

- `mobile/lib/features/goals_preferences/` — request an AI goal suggestion,
  show progress while it runs, allow cancellation, edit the suggestion, and
  persist only after an explicit save.
- `mobile/lib/features/history/` — request an AI progress insight from computed
  metrics and display it without persisting.
- A shared mobile review sheet for loading, cancel, retry, failure, and manual
  fallback states.
- Widget tests covering the confirmation-first goal flow and the insight flow.

Non-goals:

- No backend contract, schema, or AI prompt changes.
- No change to the existing program proposal review.
- No optional WBS-14.2 or WBS-16.2 client work.

## Architecture & Key Decisions

- A shared `AiRequestSheet` owns the AI request lifecycle (`CancelToken`,
  loading, timeout/failure, retry, manual fallback), so both screens behave the
  same and never persist automatically.
- Goal suggestions return through the existing `_GoalEditorSheet` prefilled and
  fully editable; saving uses the existing `POST /api/users/{uid}/goals`, which
  also updates the primary goal.
- Progress insights are displayed read-only because the API sets
  `requiresUserConfirmation: false`.
- Repository methods reject a response that claims `persisted: true` or omits
  the expected proposal field, preserving the AI-safety invariant.

## Discoveries & Blockers

- Preflight 2026-12-11: Flutter 3.47.2 and Dart 3.13.2 are available. `.NET`
  is not installed on this host, so only mobile verification is in scope.
- `main` already contains the program proposal review (`CoachChatScreen` →
  editable program form) and both backend planning endpoints.
- The goal suggestion and progress insight UI were absent.

## Validation Plan & Evidence

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Results on 2026-12-11:

- `dart format --output=none --set-exit-if-changed lib test`: 76 files, 0 changed.
- `flutter analyze`: no issues found.
- `flutter test`: 53/53 passed.
- Local analysis required the ignored CI placeholders
  `mobile/lib/firebase_options.dart` and
  `mobile/android/app/google-services.json`, copied from `mobile/tool/firebase/`.
- The two pre-existing progress tests that tapped lazily built list items now
  `pumpAndSettle` after `scrollUntilVisible`, so the post-scroll layout is
  applied before tapping.

## Remaining Work

- [x] Add the shared AI request/review sheet.
- [x] Add repository calls for goal suggestion and progress insight.
- [x] Wire the editable goal suggestion and read-only insight screens.
- [x] Add widget tests for confirmation, failure/manual fallback, and display.
- [x] Run mobile formatting, analysis, and tests; record evidence.
- [ ] Review the uncommitted diff with the user, then commit/push only after
  explicit approval.
