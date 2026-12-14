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

## Device checklist (Android)

The screen-level journey mirrors the automated scenario. Execute it on the release-candidate APK with two real Firebase accounts.

| # | Screen | Action | Expected | Result |
| --- | --- | --- | --- | --- |
| 1 | Entry / Auth | Launch the app and sign in as account A | Home loads with the signed-in profile | Pending owner (Firebase sign-in) |
| 2 | Plan | Create or open a program and schedule a session for today | The session appears in the Plan list with the correct day and time | Pending owner |
| 3 | Workout | Start the scheduled session, log two exercises, and finish | The workout is saved; the session shows as completed | Pending owner |
| 4 | Progress | Open Progress for 4, 8, and 12 weeks | Volume, muscle sets, and history include the new workout | Pending owner |
| 5 | Profile → Friends | Share the workout summary with account B's friend code | B appears as a friend after accepting | Pending owner |
| 6 | Shared inbox (account B) | Open the received workout | Owner name, exercise count, set count, and reps match | Pending owner |
| 7 | History → Share dialog (account A) | Revoke the share | Account B's inbox no longer lists it and refreshing the detail returns an error | Pending owner |
| 8 | Progress (account A) | Edit the workout load, then delete the workout | Volume recalculates after the edit; history empties after the delete | Pending owner |
| 9 | Profile → Friends (account A) | Remove the friend connection | Both accounts show no connection; history is unchanged | Pending owner |
| 10 | Isolation (account C) | Sign in as a third account and open Shared workouts | No shared workout from A is visible | Pending owner |

## Emulator verification executed on this host

Executed on 2026-12-14 with the release-mode APK built from this branch by the pinned Flutter 3.47.9 SDK.

| Check | Result |
| --- | --- |
| Release APK installs on the `Medium_Phone` AVD (`adb install`, after uninstall) | PASS — `Success`, `com.gymtracker.app` launched |
| App launches without a fatal exception (`adb shell am start -W`) | PASS — `Status: ok`, process alive, no `FATAL EXCEPTION` in logcat |
| Cold-start `TotalTime` recorded | 2,947 ms (`LaunchState: COLD`, `WaitTime: 2,978 ms`) |
| Entry screen renders | PASS — `artifacts/wbs-11.4/launch.png` (gitignored) |
| Auth screen renders and accepts navigation | PASS — `artifacts/wbs-11.4/auth.png` (gitignored) |
| APK signer | Android Debug certificate, SHA-256 `97a33b5d…80c44` (rehearsal build, not store-distributable) |

The cold-start time includes process creation, Flutter engine start, and Firebase initialization, so it is not the NFR-04 "cached primary screen" measurement. The cached-screen check needs a warmed app on the test device and remains with the owner.

Google/Firebase sign-in on this host is a hand-off item: no physical device is attached, and the AVD has no signed-in Google account or registered debug SHA-1. The owner should complete steps 1–10 on a physical phone with the registered fingerprints described in `README.md`.

## Environment

- Branch `feat/wbs-10-3-11-4-11-7-release-readiness`, stacked on the WBS-11.3 commit.
- Backend: .NET SDK 10.0.302, PostgreSQL 17 (disposable container), xUnit.
- Focused run: `WholeProductIntegrationTests` passed 1/1.
- Full backend suite: 234/234 passed; whitespace formatting clean.
- Mobile: Dart formatting unchanged, `flutter analyze` clean, 49/49 widget/unit tests passed on Flutter 3.47.9.

## Gaps and follow-up

- Screen-level steps require a physical device with live Firebase accounts; record the owner's execution date and any defect links here.
- If a step fails on the device, capture the screen recording and link a follow-up issue; do not mark the release accepted until the affected mandatory workflow has a workaround or fix.
