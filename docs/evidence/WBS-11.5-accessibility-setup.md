# Accessibility review and setup validation evidence

[WBS-11.5](../../docs/Project_Plan.md) · FR-22, FR-25, FR-26 · NFR-06

## Scope and method

The review audited all primary Android flows on `main` (`4868bbd`), including the updated Authentication/Password Reset flows (PR #74/#75), Progress & Workout Dashboard (PR #77), refactored Onboarding & Gym Story, redesigned Home & Muscle Map, Profile & Account Deletion, and Point-of-Use Privacy flows (PR #80), plus Release Readiness integration (PR #81).

- **Branch & base revision:** `feat/wbs-11-5-accessibility-and-setup-validation` based on `main` (`4868bbd`).
- **Viewports:** `390 × 844` logical pixels (primary Android phone), `320 × 640` (compact phone edge case), and `390 × 480` (keyboard-open editor edge case), evaluated at text scales `1.0` and `2.0`.
- **Automated suite:** [`mobile/test/accessibility_test.dart`](../../mobile/test/accessibility_test.dart) (**17 tests**, part of the **127-test** full Flutter suite) covering brand color freeze & WCAG contrast measurements, 200% text scaling with extreme data and compact/keyboard edge cases, TalkBack `Semantics` labels, and `>= 48 × 48 dp` touch targets.
- **Independent adversarial audit:** Read-only diff review verified zero color token modifications (`0` hex changes, `0` `onAccent` additions, `0` `Colors.white` replacements) and zero key regressions; caught and fixed 1 medium defect (Plan weekly strip width `44.3 dp` → `minWidth: 52` inside horizontal `SingleChildScrollView`) and 4 low polish items.
- **Host environment:** Windows (`windows_x64`), Flutter `3.47.9` (exact version pinned in `mobile/.fvmrc`), Dart `3.13.7`, .NET SDK `10.0.201`, Docker `29.9.2` / Docker Compose v2.

---

## Contrast checklist & Brand Contrast Acceptance Note (FR-25 / NFR-06)

Ratios are computed from `Color.computeLuminance()` across `GymColors.dark` and `GymColors.light` (left 100% unchanged from `main` `4868bbd`). Radar labels are measured after alpha blending onto `colors.card`, matching how `_RadarPainter` paints them.

### Dark theme (`GymColors.dark` — unchanged from `main`)

| Token | Hex | On `page` (`#050508`) | On `background` (`#080810`) | On `card` (`#13131F`) | Status |
| --- | --- | --- | --- | --- | --- |
| `text` | `#F0F0F8` | 17.96:1 | 17.60:1 | 16.24:1 | PASS (≥ 4.5:1) |
| `muted` | `#9292AE` | 6.73:1 | 6.60:1 | 6.09:1 | PASS (≥ 4.5:1) |
| `accent` | `#FF3D00` | 5.74:1 | 5.62:1 | 5.19:1 | PASS (≥ 4.5:1) |
| `electric` | `#00E5FF` | 13.23:1 | 12.97:1 | 11.97:1 | PASS (≥ 4.5:1) |
| `purple` | `#A855F7` | 5.14:1 | 5.04:1 | 4.65:1 | PASS (≥ 4.5:1) |
| `green` | `#22C55E` | 8.93:1 | 8.76:1 | 8.08:1 | PASS (≥ 4.5:1) |
| `amber` | `#F59E0B` | 9.48:1 | 9.29:1 | 8.57:1 | PASS (≥ 4.5:1) |
| `peach` | `#FF8C42` | 8.80:1 | 8.63:1 | 7.96:1 | PASS (≥ 4.5:1) |
| `radarLabel` (blended) | `0xB3FFFFFF` | — | — | 9.31:1 | PASS (≥ 4.5:1) |
| White `#FFFFFF` on `accent` | `#FFFFFF` / `#FF3D00` | — | 3.55:1 | — | Accepted under FR-25 (≥ 3.0:1 UI/large) |

### Light theme (`GymColors.light` — unchanged from `main`)

| Token | Hex | On `background` (`#F3F3F7`) | On `card` (`#FFFFFF`) | On `page` (`#E4E4EC`) | Status |
| --- | --- | --- | --- | --- | --- |
| `text` | `#14141C` | 16.55:1 | 18.32:1 | 14.48:1 | PASS (≥ 4.5:1 all surfaces) |
| `muted` | `#58586E` | 6.25:1 | 6.92:1 | 5.47:1 | PASS (≥ 4.5:1 all surfaces) |
| `accent` | `#CC2E00` | 4.79:1 | 5.31:1 | 4.20:1 | PASS on content surfaces (≥ 4.5:1); ≥ 3.0:1 on `page` |
| `electric` | `#097B8A` | 4.51:1 | 4.99:1 | 3.94:1 | PASS on content surfaces (≥ 4.5:1); ≥ 3.0:1 on `page` |
| `purple` | `#7C3AED` | 5.15:1 | 5.70:1 | 4.51:1 | PASS (≥ 4.5:1 all surfaces) |
| `green` | `#15803D` | 4.53:1 | 5.02:1 | 3.97:1 | PASS on content surfaces (≥ 4.5:1); ≥ 3.0:1 on `page` |
| `amber` | `#C2410C` | 4.68:1 | 5.18:1 | 4.10:1 | PASS on content surfaces (≥ 4.5:1); ≥ 3.0:1 on `page` |
| `peach` | `#B84810` | 4.78:1 | 5.29:1 | 4.18:1 | PASS on content surfaces (≥ 4.5:1); ≥ 3.0:1 on `page` |
| `radarLabel` (blended) | `0xB3141424` | — | 6.70:1 | — | PASS (≥ 4.5:1) |
| White `#FFFFFF` on `accent` | `#FFFFFF` / `#CC2E00` | — | 5.31:1 | — | PASS (≥ 4.5:1) |

### Brand Contrast Acceptance Note (`FR-25`)

- **Decision:** Keep `main`'s established brand palette 100% frozen (no color token mutations and no dark-text-on-orange inversion).
- **Evidence & rationale:**
  1. Every dark-theme text and semantic token (`text`, `muted`, `accent`, `electric`, `purple`, `green`, `amber`, `peach`, `radarLabel`) meets **WCAG 2.1 AA ≥ 4.5:1** on all three dark surfaces (`page`, `background`, `card`).
  2. Every light-theme text and semantic token, as well as white text on light `accent` (`#CC2E00` = **5.31:1**), meets **WCAG 2.1 AA ≥ 4.5:1** on every content surface (`background #F3F3F7` and `card #FFFFFF`).
  3. **Accepted trade-off #1 (Dark CTA buttons):** White bold uppercase button text (`#FFFFFF`) on the signature dark orange accent (`#FF3D00`) measures **3.55:1**, which passes the WCAG 2.1 AA **3.0:1** threshold for UI components and large/bold controls while falling below the 4.5:1 normal-body-text threshold. Switching CTA text to near-black (`#080810`) degrades the dark-theme visual hierarchy and brand identity; therefore `#FF3D00` + `#FFFFFF` is retained as a documented acceptance decision under `FR-25` and guarded against accidental drift in `mobile/test/accessibility_test.dart`.
  4. **Accepted trade-off #2 (Light outer scaffold frame):** Light-theme semantic colors against the outer `page` edge (`#E4E4EC`) measure **3.94–4.20:1** (well above 3.0:1). Primary text and `muted` labels on `page` still exceed **5.47–14.48:1**, and all interactive cards render on `background`/`card` surfaces where every token exceeds **4.51:1**.

---

## 200% text-scaling checklist

`TextScaler.linear(2.0)` was exercised across `390 × 844`, compact `320 × 640`, and keyboard-constrained `390 × 480` viewports with extreme data (3-digit weekly counts: `128 sets`, `1,450 reps`, long display name `'Alexander Bartholomew Montgomery-Wellington III'`, pending invitation, scheduled session, 8-week progress data, and loaded workout program). Zero `RenderFlex` overflows or unhandled exceptions occurred.

Defects fixed (all strictly non-color):
- **Bottom navigation** (`dashboard_bottom_navigation.dart`): `barHeight` scales with text scale (`62 + max(0, scale - 1) * 16`).
- **Auth & Password Reset** (`auth_widgets.dart`, `email_sent_screen.dart`): `AuthPrimaryButton` / `AuthSecondaryButton` switched from fixed `height: 52 * scale` to `ConstrainedBox(minHeight: max(48, 52 * scale))` with wrapping text; decorative Google `'G'` badge isolated with `TextScaler.noScaling`; `AuthDivider` label and `EmailSentScreen` `'Reset link sent again'` row wrapped in `Flexible`.
- **Onboarding & Gym Story** (`onboarding_screen.dart`, `onboarding_widgets.dart`, `gym_story_editor.dart`, `gym_story_step.dart`): `_ImperialStepperBox` stacks vertically at `textScale >= 1.5` or width `< 360 dp`; Summary `ThemeMode` selector switches to vertical `SelectablePanel`s at `textScale >= 1.5`; `OnboardingOutlineButton` uses `minHeight`; `GymStoryEditor` switches to scrollable multiline layout under short/scaled viewports and uses `minHeight` on `'DONE'`; `_PromptCard` allows 2-line wrapping.
- **Home** (`home_tab.dart`, `home_bento_cards.dart`): `_MuscleFocusCard` drops to 2 columns (`1` when `< 290 dp`) at `>= 1.5x` with `Flexible` set counts; `TodayWorkoutCard` (`recent_program` and fallback variants) stacks action buttons at `>= 1.5x`; `WeeklyBentoRow` stacks Volume & KPI cards at `>= 1.5x`; `ThisWeekActivityCard` trailing stats wrapped in `Flexible`.
- **Plan** (`plan_page.dart`): weekly day strip uses horizontal `SingleChildScrollView` + `Row` with `minWidth: 52, minHeight: 87` (grows vertically at 200% without shrinking tile width); calendar footer and `_focusCard` metadata use `Wrap`; `START WORKOUT` / `SCHEDULE WORKOUT` / `Open workout` use `minHeight: 48` + `Flexible` labels; `_moveRow` / `_recoveryRow` use `minHeight: 71`; `_edit` `AlertDialog` sets `scrollable: true`.
- **Workouts & Library** (`workout_screen.dart`, `workout_move_card.dart`, `workout_library_screen.dart`, `coach_chat_screen.dart`): `WORKOUT` and `CURRENT WORKOUT` headers use `Wrap`; horizontal set-chip strip scales height with text scale; `_SetInput` / `_SetChip` / `_EditorActionButton` / `_actionButton` / `_durationChip` / `_promptChip` / program cards (`minHeight: 214`) / `_moveRow` (`minHeight: 53`) use flexible constraints.
- **Profile, Friends, Goals & Sharing** (`profile_page.dart`, `friends_screen.dart`, `goals_preferences_screen.dart`, `workout_sharing_dialog.dart`, `progress_screen.dart`): Profile hero header switched from fixed `height: 200` to `ConstrainedBox(minHeight: 200)` + `FittedBox` avatar initials; `_MetricChip`, `_ThemeButton`, `profile-add-photo-prompt`, `_profileValue`, and `_DeleteAccountSheet` buttons adapt/stack at high text scales; Goals reminder selector switches to `Wrap` of `ChoiceChip`s at `>= 1.5x`; all `AlertDialog`s in Friends, Goals, and Workout Sharing set `scrollable: true`; Progress empty chart container uses `minHeight: 154`.

---

## Labelling checklist (`Semantics` / `Tooltip`)

- **Bottom navigation** (`dashboard_bottom_navigation.dart`): `Semantics(button: true, container: true, excludeSemantics: true, selected: ..., label: 'Home' | 'Progress' | 'Workout' | 'Plan' | 'Profile')`.
- **Back & close controls:** `Back to workouts` (`workout_library_screen.dart`), `Back to workout` (`coach_chat_screen.dart`), `Close editor` (`transformation_view.dart`), `Back` (`progress_screen.dart`, `forgot_password_screen.dart`, `onboarding_screen.dart`).
- **Home & Muscle Map:** `Open expanded weekly muscle map` (`muscle-map-preview`), `Open muscle map` (`excludeSemantics: true`), `Syncing workouts` (`CircularProgressIndicator`), and descriptive muscle status summary on `MuscleMapScreen`.
- **Onboarding & Profile:** `SelectablePanel` (`button: true, selected: ...`), `InlineUnitToggle` (`selected: ...`), `StepperValue` & `_ImperialStepperBox` (`Decrease <unit>` / `Increase <unit>` tooltips), `SummaryStat` (`Edit <label>, <value> <unit>`), `GymStoryStep` (`Write/Edit your training story`), `_ThemeButton` (`Dark/Light/System theme`, `excludeSemantics: true`), and `_DeleteAccountSheet` password visibility toggle (`Show password` / `Hide password`).
- **Workouts, Progress & Sharing:** `+ SET` / `− SET` (`Add set` / `Remove set`), `_MetricCard` `MiniChartPainter` (`image: true, label: '<metric> trend chart'`), decorative quote excluded (`ExcludeSemantics`), and `Semantics(liveRegion: true)` on sharing error banners.

---

## 48 dp touch-target checklist

Global button defaults in `mobile/lib/core/theme/gym_theme.dart` now enforce `minimumSize: const Size(48, 48)` for `FilledButton`, `OutlinedButton`, `TextButton`, and `IconButton` (with zero color changes).

Measured with `tester.getSize` at text scale `1.0` in `mobile/test/accessibility_test.dart`:

| Control group | Result |
| --- | --- |
| Bottom navigation destinations (5 tabs) | ≥ 48 × 48 dp |
| Entry `Create account` / `Sign in` & `ForgotPasswordScreen` back button (390 & 320 dp viewports) | ≥ 48 dp |
| Home sync, invite accept/decline, start/schedule/plan CTAs, `MUSCLE MAP`, gender toggle | ≥ 48 dp |
| Plan weekly day tiles (`plan-day-*`), `See All`, calendar launcher, prev/next month, Today, grid rows, Start/Schedule/Open | ≥ 48 × 48 dp |
| Workout library launcher, back, filters, explore, active `timer-toggle` / `finish-workout`, duration chips, `Start over`, `+ SET` / `− SET`, coach back & prompts | ≥ 48 dp |
| Progress view switch, period chips, detail back, Transformation tabs/toggles/inputs/export/photo edit | ≥ 48 dp |
| Profile theme buttons (`Dark`/`Light`/`System`), add-photo CTA, Delete Account actions | ≥ 48 dp |
| Onboarding back button (320 dp clamped), `SelectablePanel`, `InlineUnitToggle`, `StepperValue`, `_ImperialStepperBox`, `SummaryPanel` Edit, `OnboardingOutlineButton` | ≥ 48 dp |

---

## Clean setup reproduction

An isolated clean filesystem copy of the working tree was created outside the repository with `.git`, `.env`, build outputs, and gitignored local Firebase files excluded, and the documented setup steps were executed from that copy.

### Backend (Docker Compose + .NET formatting)

```powershell
Copy-Item .env.example .env
docker compose up --build -d
# Verified against isolated project wbs115clean (host port override 18080 to avoid clashing with an existing local :8080 service)
Invoke-WebRequest -UseBasicParsing http://localhost:18080/health
Invoke-WebRequest -UseBasicParsing http://localhost:18080/openapi/v1.json
docker compose down -v
dotnet format whitespace GymTracker.slnx --verify-no-changes
```

**Outcome (PASS):**
- `docker compose up --build -d` built `gymtracker-api:local` from scratch (151.2 s cold / 9.4 s warm), started PostgreSQL 17 (`Healthy`), ran EF Core migrations on startup, and started the API.
- `GET /health` returned HTTP `200` with body `{"status":"ok"}`.
- `GET /openapi/v1.json` returned HTTP `200` (`139,392` bytes).
- `docker compose down -v` exited `0` and removed containers, network, and volume cleanly.
- `dotnet format whitespace GymTracker.slnx --verify-no-changes` exited `0`.
- `dotnet test GymTracker.slnx` passed **324/324** against PostgreSQL 17 (including a 1-line opt-in fix in `WholeProductIntegrationTests.cs` aligning PR #81 with PR #80's `allow_friend_requests = false` default).

### Mobile (Flutter + CI placeholders + debug APK)

```powershell
Set-Location mobile
Copy-Item tool/firebase/firebase_options.ci.dart lib/firebase_options.dart
Copy-Item tool/firebase/google-services.ci.json android/app/google-services.json
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

**Outcome (PASS):**
- `flutter pub get --enforce-lockfile` resolved strictly from committed `pubspec.lock`.
- `dart format --output=none --set-exit-if-changed lib test`: `Formatted 90 files (0 changed)` (2.72 s).
- `flutter analyze`: `No issues found!` (3.5 s).
- `flutter test`: **127/127 tests passed** (17 accessibility & edge-case tests + 110 existing regression/integration tests, 9 s).
- `flutter build apk --debug`: succeeded in 77.2 s, producing `build/app/outputs/flutter-apk/app-debug.apk` (**170.5 MB** / `178,734,193` bytes). Total clean-copy mobile workflow time: 118.2 s.

*(Note: During full regression testing, `mobile/test/whole_product_integration_test.dart` surfaced a pre-existing PR #80/#81 interaction on `main` where `FriendsScreen` and `WorkoutSharingDialog` displayed PR #80's point-of-use privacy prompts and renamed `'Sharing'` → `Key('workout-share-button')`; `whole_product_integration_test.dart` and `home_tab_test.dart` scroll visibility were updated so all 127/127 tests pass cleanly.)*

---

## Limitations

- Live Firebase Auth, Google Sign-In, App Check, and FCM push delivery were not exercised in the clean-copy build; the clean build uses the documented inert CI placeholders (`mobile/tool/firebase/`), and widget tests use the fake repositories.
- TalkBack traversal was verified via Flutter's semantics tree (`tester.ensureSemantics()` / `find.bySemanticsLabel` / `find.byTooltip`) and code review rather than on a physical TalkBack device.
- On the validation host, an existing local service occupied port `8080`, so the clean-copy Compose check mapped the container's internal `8080` to host port `18080` via a temporary scratch override file while keeping the repository's `compose.yaml` untouched.

---

## Acceptance decision & Second-Member Sign-Off (WBS-11.5 / FR-26 / NFR-06)

All primary flows meet the 200% text-scaling, TalkBack labelling, and 48×48 dp touch-target checklist, the documented clean-copy backend and mobile setup reproduces cleanly, and the frozen brand contrast trade-offs are explicitly accepted under `FR-25`.

### Second-member PR review & setup reproduction sign-off

| Check | Reviewer (teammate who did not author the screens) | Environment / OS | Result | Date |
| --- | --- | --- | --- | --- |
| Accessibility checklist review (`NFR-06`) & PR code review | *(Pending PR peer review)* | — | Pending | — |
| Independent setup reproduction (`README.md` / `mobile/README.md`, `FR-26`) | *(Pending second-member run)* | — | Pending | — |
