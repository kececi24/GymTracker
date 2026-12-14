# Whole-product integration evidence

WBS-11.4 · Requirements FR-07–FR-13, FR-19–FR-20, NFR-07–NFR-08.

## Automated cross-feature scenario

`backend/GymTracker.Api.Tests/WholeProductIntegrationTests.cs` drives three accounts through one continuous journey. It complements the per-feature suites by proving the seams between scheduling, logging, progress, private sharing, revocation, editing, and unfriending.

| Step | Assertion |
| --- | --- |
| Schedule a session from an owned program | The session appears in the owner's date-range list with the program version attached |
| Log a workout linked to the session | The workout is created and the session stores its `completedWorkoutId` |
| Progress recalculates | Weekly volume, muscle set counts, and history reflect the logged sets; another account sees no history |
| Share the workout summary | The recipient reads the summary (owner name, exercise/set counts, total repetitions) and it appears in their inbox |
| Revocation | The recipient immediately receives `404` and the inbox is empty; a third account never saw the share |
| Edit and delete | Editing recalculates weekly volume; deleting clears history and unlinks the session |
| Unfriend | Both accounts lose the connection while workout history stays intact |

Run it with:

```powershell
dotnet test GymTracker.slnx --filter "FullyQualifiedName~WholeProductIntegrationTests"
```

## Automated Flutter cross-screen scenario

`mobile/test/whole_product_integration_test.dart` drives three signed-in accounts (`alice`, `bob`, `charlie`) through the real Flutter navigation shell (`GymTrackerApp`) backed by a shared multi-account fixture across `PlanPage`, `ProgressScreen`, `WorkoutSharingDialog`, and `FriendsScreen`:

- Scheduling a session on `Plan`, linking a completed workout, and switching `Progress` across `8`, `4`, and `12` week ranges;
- Connecting `alice` and `bob` in `Profile → Friends`, sharing the completed summary from `Progress → Workout Detail → Sharing`, verifying `bob` sees matching exercise/set/repetition counts, and verifying `charlie` sees neither progress nor shares;
- Revoking access and verifying `bob`'s shared inbox empties immediately;
- Editing the workout load (`80 kg` → `100 kg`) and deleting the workout in `Progress`, verifying recalculated records, emptied history, and unlinked session state;
- Removing the friend connection and verifying both accounts clear it.

Running this cross-screen test surfaced and resolved two real mobile layout overflow defects in `mobile/lib/features/plan/plan_page.dart`: missing `isExpanded: true` / ellipsis on the program `DropdownButtonFormField` in the schedule dialog, and a fixed `height: 82` on `_quoteCard` that clipped on 390 dp viewports.

Run it from `mobile/` with:

```powershell
flutter test test/whole_product_integration_test.dart
```

## Device checklist (Android)

The screen-level journey mirrors the automated scenario. Executed live on **2026-12-14** on the Android 16 emulator (`Medium_Phone` AVD, `sdk_gphone64_x86_64`, `emulator-5554`) running the debug build pointed at the local Docker Compose PostgreSQL backend (`http://10.0.2.2:8080`) with real Firebase Authentication (`gymtracker-dd0d6`, `FirebaseAuth__AllowDevelopmentTokens=false`) across three live email/password accounts (`WbsAlpha`/`WbsAlpha2`, `WbsBeta2`, `WbsGamma`).

| # | Screen | Action | Expected | Result |
| --- | --- | --- | --- | --- |
| 1 | Entry / Auth | Launch the app, register/sign in with live Firebase Auth, and complete onboarding | Home loads with the signed-in profile (`WbsAlpha`) | **PASS (emulator)** — verified `HEY, WBSALPHA` + `GET /api/users/{uid}/profile` HTTP 200 |
| 2 | Plan | Create a program (`WbsStrength`) and schedule a session for today (`14/12/2026`, `6:00 PM`) | The session appears in `TODAY'S FOCUS` and `TODAY'S PLAN` with both moves planned | **PASS (emulator)** — `artifacts/wbs-11.4/step2-plan.png` |
| 3 | Workout | Start the scheduled session, log two weighted exercises (`60 kg × 10` Row, `80 kg × 10` Deadlift), and finish | Workout syncs (`Workout synced.`) and Plan marks both moves `Completed` | **PASS (emulator)** — `artifacts/wbs-11.4/step3-workout-finished.png` |
| 4 | Progress | Open Progress for `4`, `8`, and `12` weeks | Volume (`1400 kg·reps`), session count (`1`), PRs (`60 kg` / `80 kg`), muscle radar (`BACK 100.0%`), and history (`2026-12-14 · 2 sets`) match across all three ranges | **PASS (emulator)** — `artifacts/wbs-11.4/step4-progress.png` |
| 5 | Profile → Friends & Privacy | Add `WbsBeta2` by friend code, accept as `WbsBeta2`, confirm sharing enabled, and share `2026-12-14` from **Progress → History → Sharing** | `WbsBeta2` appears as a friend and the workout shows `Revoke access for WbsBeta2` | **PASS (emulator)** — `artifacts/wbs-11.4/step5-shared.png` |
| 6 | Shared inbox (account B) | Open the received workout as `WbsBeta2` | Owner (`WbsAlpha2`), `Mon, Dec 14`, `Exercises: 2`, `Sets: 2`, `Repetitions: 16` match | **PASS (emulator)** — `artifacts/wbs-11.4/step6-received.png` |
| 7 | History → Share dialog (account A) | Revoke the share for `WbsBeta2` | `WbsAlpha2` sees `You haven’t shared this workout.` and `WbsBeta2` immediately sees `No workout summaries shared with you.` | **PASS (emulator)** — `artifacts/wbs-11.4/step7-revoked.png` |
| 8 | Progress (account A) | Edit Barbell Back Squat load (`40 kg` → `100 kg`), then delete the workout | Volume recalculates (`600` → `1080 kg·reps`) and `BEST LOAD` updates to `100 kg`; after delete, history shows `No completed workouts yet.` | **PASS (emulator)** — `artifacts/wbs-11.4/step8-edited.png`, `step8-deleted.png` |
| 9 | Profile → Friends (account A) | Remove `WbsBeta2` | Both `WbsAlpha2` and `WbsBeta2` show `No friends yet.` | **PASS (emulator)** — `artifacts/wbs-11.4/step9-unfriended.png` |
| 10 | Isolation (account C) | Register/sign in as `WbsGamma` **while the A2 → B2 share is active** and open **Friends & Sharing** | Shows `No friends yet.` and `No workout summaries shared with you.` | **PASS (emulator)** — `artifacts/wbs-11.4/step10-isolation.png` |

## Emulator verification executed on this host

Executed on 2026-12-14 on the `Medium_Phone` AVD (`sdk_gphone64_x86_64`, Android 16) with both the rebuilt release-mode APK and the local-HTTP debug build (required for cleartext `http://10.0.2.2:8080` against Docker Compose).

| Check | Result |
| --- | --- |
| Rebuilt release APK clean-install (`adb uninstall` then `adb install -r`) | **PASS** — `Success`, SHA-256 `0fe1a33e…2e027` |
| Rebuilt release APK cold launch (`adb shell am start -W`) | **PASS** — `Status: ok`, `LaunchState: COLD`, `TotalTime: 1,646 ms`, `WaitTime: 1,654 ms`, process alive, 0 fatal exceptions |
| Entry & Auth screens render | **PASS** — `artifacts/wbs-11.4/launch.png`, `artifacts/wbs-11.4/auth.png` (gitignored) |
| Live 10-step signed-in walkthrough (debug APK + real Firebase Auth `gymtracker-dd0d6` + Compose PostgreSQL) | **PASS (10/10)** — screenshots in `artifacts/wbs-11.4/step2-plan.png` through `step10-isolation.png` (gitignored) |
| APK signer | Android Debug certificate (rehearsal build, not store-distributable without `mobile/android/key.properties`) |

## Observed defects during integration

1. **Resolved (`mobile/lib/features/plan/plan_page.dart`):** Two layout overflow defects on 390 dp viewports (`DropdownButtonFormField` missing `isExpanded: true` in the schedule dialog and fixed `height: 82` on `_quoteCard`) — fixed and covered by `whole_product_integration_test.dart`.
2. **Recorded for WBS-11.9 (`mobile/lib/features/workouts/workout_screen.dart`):** Closing a modal bottom sheet (`Create Program` or set editor) while the Android soft keyboard is still visible can trigger Flutter's debug-mode `'_dependents.isEmpty'` assertion because `TextEditingController.dispose()` runs synchronously right after `showModalBottomSheet` returns before the exit animation finishes. Dismissing the keyboard first avoids it, and local SQLite draft persistence prevented any data loss on restart.

## Environment

- Branch `feat/wbs-10-3-11-4-11-7-release-readiness`, stacked on the WBS-11.3 commit.
- Backend: .NET SDK 10.0.302, PostgreSQL 17 (disposable container + Compose stack), xUnit.
- Focused run: `WholeProductIntegrationTests` passed 1/1.
- Full backend suite: 234/234 passed; whitespace formatting clean.
- Mobile: Dart formatting unchanged, `flutter analyze` clean, 50/50 widget/unit tests passed on Flutter 3.47.9 (including `whole_product_integration_test.dart`).

## Gaps and follow-up

- Steps 1–10 were verified live on the Android 16 emulator with Firebase email/password accounts against local Docker Compose; a physical-phone confirmation (including Google Sign-In with registered SHA-1 and production HTTPS backend) remains recommended before final acceptance.
- Resolve the low-severity debug-mode controller disposal assertion in `workout_screen.dart` during WBS-11.9.
