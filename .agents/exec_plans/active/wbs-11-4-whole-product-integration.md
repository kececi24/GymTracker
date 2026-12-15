# WBS-11.4 Whole-product integration

## Goal & WBS / Issue reference

Prove the scheduling, logging, progress and sharing features work together across screens, including revocation and recalculation.

- WBS activity: `WBS-11.4` in `docs/Project_Plan.md`
- Requirements: FR-07–FR-13, FR-19–FR-20, NFR-07–NFR-08
- Branch: `feat/wbs-10-3-11-4-11-7-release-readiness`

## Scope & Non-goals

In scope:

- An API-level end-to-end test that drives two accounts through one continuous scenario: schedule, link a logged workout, recalculate progress, share, revoke, unfriend, edit/delete, and verify isolation.
- A device checklist covering the same flow across the Android screens, executed on the available emulator where possible and completed by the owner on a physical phone for the Firebase sign-in portions.
- `docs/evidence/WBS-11.4-whole-product-integration.md`.

Non-goals:

- New product features or schema changes.
- Replacing the per-feature suites; this test proves the seams between them.

## Architecture & Key Decisions

- Reuse `PostgresApiFactory` and the existing request/response records; no new fixtures.
- Use unique UIDs and relative dates so the scenario is isolated from other tests.
- Assert both the visible outcome and the isolation outcome (the other account sees nothing until a share exists).
- Treat the device checklist as executed only where a screenshot or recorded observation exists; otherwise mark it pending with the reason.

## Discoveries & Blockers

- The host has a `Medium_Phone` emulator but no physical device. Real Google/Firebase sign-in on the emulator is not guaranteed; device-only steps will be recorded as a hand-off checklist.
- There is no `integration_test/` harness in `mobile/`; the cross-screen verification will be a documented manual checklist plus API-level automation.

## Validation Plan & Evidence

```powershell
dotnet test GymTracker.slnx --filter "FullyQualifiedName~WholeProductIntegrationTests"
dotnet test GymTracker.slnx
```

Device: `flutter build apk --debug`, install on the emulator, walk the checklist, record results.

## Remaining Work

- [x] Add `WholeProductIntegrationTests` (backend) and `whole_product_integration_test.dart` (Flutter cross-screen).
- [x] Fix two layout overflow defects in `mobile/lib/features/plan/plan_page.dart` surfaced by the cross-screen widget test.
- [x] Run the focused and full backend (234/234) and mobile (50/50) suites.
- [x] Execute all 10 live Firebase screen-level steps on the Android 16 emulator against Docker Compose (`step1-home.png`..`step10-isolation.png`).
- [x] Record evidence (including the observed debug-mode `workout_screen.dart` controller-disposal defect for WBS-11.9; resolved and pinned by WBS-11.9 regression cases).
- [ ] Optional physical-phone confirmation (with Google Sign-In SHA-1) before final release sign-off.
