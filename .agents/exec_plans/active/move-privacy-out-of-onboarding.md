# ExecPlan: Move Privacy Choices Out of Onboarding

## Goal

Remove the Privacy & Access onboarding step, delete the unused `allowTracking` setting end to end, default incoming friend requests to `false` (including migrating existing accounts while preserving existing connections and pending requests), and move friend-request and workout-sharing choices to explicit, account-scoped point-of-use flows with TDD verification.

## Scope & Locked Product Decisions

1. **Onboarding & tracking removal**
   - Remove `OnboardingStep.privacy`, its `Keep All Private` action, its `Privacy & access` summary panel, and social/tracking draft & onboarding payload fields. Training styles lead directly to Summary (8 steps total).
   - Map saved onboarding drafts at former step indices `7` (old privacy) or `8` (old summary) to the new `summary` index (`7`).
   - Remove `allowTracking` completely from mobile models, UI, API DTOs, backend entity, `UserAccountPersistence`, and PostgreSQL via EF Core migration. Do not add any native tracking prompt.
   - Delete `PrivacyAccessScreen` / `PrivacyAccessContent` (`mobile/lib/features/goals_preferences/privacy_access_scene.dart`) and remove its entry points from `ProfilePage` and `GoalsPreferencesScreen`.
   - Keep the registration `Privacy Policy & Terms` notice (`auth_screen.dart`), updating copy to reflect point-of-use controls.
   - Preserve `mobile/lib/features/onboarding/presentation/widgets/gym_story_step.dart` untouched (unrelated uncommitted user work).

2. **Friend requests (opt-in at point of use)**
   - Change `allow_friend_requests` DB/entity/raw-SQL/DTO default to `false` and set existing accounts to `false` in the EF Core migration while preserving `friend_connections` (accepted and pending) and `workout_shares`.
   - Add account-scoped `friendRequestsPromptAnswered` (`friend_requests_prompt_answered`, default `false`) on `user_accounts`, exposed on profile/preferences GET and updatable via `PUT /api/users/{uid}/preferences`.
   - First opening of `Profile -> Friends & Sharing` loads preferences and shows an in-app explanation (`Enable requests` / `Not now`, with error + retry on failed save). Persist `friendRequestsPromptAnswered` independently of `allowFriendRequests`.
   - Always display incoming request status on `FriendsScreen` with `Enable requests` when off and a turn-off control when on. Sending requests, managing existing connections/pending requests, and reading shared workouts remain usable while incoming requests are off.

3. **Workout sharing (opt-in at point of use, never automatic)**
   - Friendship alone never exposes workouts; full workout records remain owner-only. Only an explicit share of one completed, synced workout summary with one selected friend grants access.
   - Add account-scoped `workoutSharingPromptDismissed` (`workout_sharing_prompt_dismissed`, default `false`) on `user_accounts`, exposed on profile/preferences GET and updatable via `PUT /api/users/{uid}/preferences`.
   - Show the sharing explanation only when tapping **Share** on a completed, synced workout: `Continue to sharing`, `Keep this workout private`, and `Don't show this explanation again` (hides explanation only; never creates or auto-approves shares).
   - Continuing enables `allowWorkoutSharing` if needed (with resume confirmation if paused with existing unrevoked grants), then requires selecting a friend and confirming **Share summary** for each workout and recipient.
   - Preserve individual share revocation and pause/resume sharing on `FriendsScreen` (with clear pause explanation and confirmation before resuming unrevoked grants).
   - Offline/unsynced local workouts remain private and show **Sync to share** until sync yields a server ID; never queue automatic shares.

4. **Documentation**
   - Update `docs/API_Reference.md` and `docs/Requirements_Specification.md`.

## Environment Preflight Results

- `.NET SDK`: `10.0.201`, `dotnet ef`: `10.0.14`.
  - In sandbox: `dotnet build --no-restore`, `dotnet ef migrations add/has-pending-model-changes --no-build`.
  - Outside sandbox (`BypassSandbox: true`): `dotnet format whitespace`, `dotnet test`, `dotnet ef database update`, `docker`.
- `Flutter`: `3.47.9`, `Dart`: `3.13.7`.
  - In sandbox: `C:\flutter\bin\cache\dart-sdk\bin\dart.exe --suppress-analytics format ...` (note `flutter.bat` hits `C:\flutter\bin\cache\lockfile` access error inside sandbox).
  - Outside sandbox (`BypassSandbox: true`): `flutter analyze`, `flutter test`.
- `Docker`: `29.9.2` running. Existing `gymtracker-db-1` / `gymtracker-api-1` remain untouched; use disposable `postgres:17-alpine` container (`gymtracker-test-pg` on `127.0.0.1:5439`) for migration/integration tests and remove afterward.
- Baseline working tree: only `M mobile/lib/features/onboarding/presentation/widgets/gym_story_step.dart` (must remain untouched). Git is strictly read-only.

## Architecture & Key Touchpoints

- **Backend**:
  - `backend/GymTracker.Api/Data/GymTrackerDbContext.cs` (`UserAccount` entity + Fluent config)
  - `backend/GymTracker.Api/Data/UserAccountPersistence.cs` (raw SQL `INSERT INTO user_accounts`)
  - `backend/GymTracker.Api/Data/Migrations/<timestamp>_MovePrivacyToPointOfUse.cs` (follows `20261214134936_ExpandGoalTypes`)
  - `backend/GymTracker.Api/Endpoints/GoalsAndPreferencesEndpoints.cs`
  - `backend/GymTracker.Api/Endpoints/IdentityAndProfileEndpoints.cs`
  - `backend/GymTracker.Api/Endpoints/WorkoutShareEndpoints.cs` (update error copy referencing `Profile > Privacy Settings`)
  - `backend/GymTracker.Api.Tests/GoalsAndPreferencesEndpointsTests.cs`
  - `backend/GymTracker.Api.Tests/FriendSharingEndpointsTests.cs`
- **Mobile**:
  - `mobile/lib/features/goals_preferences/goals_preferences_models.dart`
  - Delete `mobile/lib/features/goals_preferences/privacy_access_scene.dart`
  - `mobile/lib/features/goals_preferences/goals_preferences_screen.dart`
  - `mobile/lib/features/profile/profile_page.dart`
  - `mobile/lib/features/auth/auth_screen.dart`
  - `mobile/lib/features/onboarding/data/onboarding_options.dart`
  - `mobile/lib/features/onboarding/presentation/onboarding_screen.dart`
  - `mobile/lib/features/profile/friends_screen.dart`
  - `mobile/lib/features/history/workout_sharing_dialog.dart`
  - `mobile/lib/features/history/progress_screen.dart`
  - `mobile/test/support/test_harness.dart`
  - `mobile/test/goals_preferences_test.dart`
  - `mobile/test/friend_sharing_test.dart`
  - `mobile/test/progress_screen_test.dart`
- **Docs**:
  - `docs/API_Reference.md`
  - `docs/Requirements_Specification.md`

## Progress & Verification Log

- [x] Inspected working tree, repo rules, backend, mobile, and docs; completed dependency preflight.
- [x] Wrote failing TDD tests (backend & mobile) and verified expected baseline failures (`allowTracking` present, `allowFriendRequests` defaulting `true`, old privacy step / copy / missing point-of-use prompts).
- [x] Implemented backend schema, `20261214153038_MovePrivacyToPointOfUse` EF migration (explicit `DropColumn` + `AddColumn` + `UPDATE user_accounts SET allow_friend_requests = FALSE;`), `UserAccountPersistence` raw SQL, and endpoint contracts.
  - Verified `dotnet ef migrations has-pending-model-changes`: no pending model changes.
  - Verified EF upgrade on disposable PostgreSQL 17 with seeded pre-migration accounts (`allow_tracking = TRUE`, `allow_friend_requests = TRUE`, `allow_workout_sharing = TRUE`), accepted & pending `friend_connections`, and active `workout_shares`: `allow_tracking` dropped, migrated accounts set to `allow_friend_requests = FALSE` and both prompt flags `FALSE`, and existing friendships, pending requests, `allow_workout_sharing`, and active workout shares preserved.
  - Verified rollback to `20261214134936_ExpandGoalTypes` and clean re-upgrade to `20261214153038_MovePrivacyToPointOfUse`; removed disposable container `gymtracker-test-pg`.
- [x] Implemented mobile model updates, deleted `privacy_access_scene.dart`, removed onboarding privacy step & summary panel (8-step flow, legacy draft indices 7 & 8 clamp to summary index 7), updated Profile / Goals & Preferences / Auth registration copy, and fixed narrow-screen header overflow in `gym_story_editor.dart`. Preserved unrelated `gym_story_step.dart` edits untouched.
- [x] Implemented mobile point-of-use UX in `FriendsScreen` (first-visit explanation, retry on failure, incoming requests toggle, pause/resume sharing with confirmation for unrevoked grants), `WorkoutSharingDialog` (explanation with "Don't show again", explicit recipient selection + confirmation, paused/revoke handling), and `ProgressScreen` ("Sync to share" on offline/unsynced local workouts).
- [x] Updated `docs/API_Reference.md` and `docs/Requirements_Specification.md`.
- [x] Ran full checks:
  - `dotnet format whitespace GymTracker.slnx --verify-no-changes`: passed (exit 0)
  - `dotnet test GymTracker.slnx`: 254/254 passed (0 failed, 0 skipped)
  - `dart format --output=none --set-exit-if-changed lib test` (via `dart.exe --suppress-analytics`): 0 changed across 88 files
  - `flutter analyze`: no issues found
  - `flutter test`: 109/109 passed (0 failed; also updated `home_tab_test.dart` for the full-date Home header format and hardened midnight/resume date rollover in `home_page.dart`).
- [x] Read-only `git status` / `git diff` audit complete; Git remained strictly read-only.
