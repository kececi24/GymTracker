# GymVia Full Redesign — Hybrid Flutter + Rive Handoff & Remaining PR Roadmap

> **Branch:** `refactor/theme-update`
> **Design System Source (now inside repo root):** `design/` (`design/DESIGN_SYSTEM.md`, `design/data/theme_tokens.rml`, `design/data/view_models.rml`, `design/screens/`, `design/components/`, and `design/previews/` PNG snapshots)
> **Flutter App:** `mobile/`

---

## 1. Core Architecture & Non-Negotiable Rules

We use a **Hybrid Flutter + Rive Architecture**:
- **Flutter (Impeller) owns** all screen layouts, scrolling, forms (`TextField`), API/backend state, navigation, charts, and accessibility — faithfully adapted to match the exact visual craft, spacing, colors, and motion of `design/`.
- **Rive (`.riv` + Data Binding) owns ONLY** the lean, standalone reusable animated micro-components already compiled into `mobile/assets/rive/gymvia_animations.riv` (986 KB, animations-only — no prototype screens):
  - `GimoMascotView` & `GimoSideRunView` (`mobile/lib/shared/rive/gimo_mascot_view.dart`)
  - `RiveSetCheckButton` (`mobile/lib/shared/rive/rive_set_check_button.dart`)
  - `RiveRestTimerCard` (`mobile/lib/shared/rive/rive_rest_timer_card.dart`)
  - `RiveFocusMusclesBody` (`mobile/lib/shared/rive/rive_focus_muscles_body.dart`)
  - `RiveCelebrationOverlay` & `RiveGreenSpinOverlay` (`mobile/lib/shared/rive/rive_celebration_overlay.dart`)
  - `RiveThemeOrbButton` (`mobile/lib/shared/rive/rive_theme_orb_button.dart`)

### Strict Engineering Guardrails
1. **Zero Data/Domain/Sync Breakage**: Never alter `data/`, `domain/`, `core/sync/`, or `core/storage/` unless explicitly required — keep all redesign work in presentation/theme layers.
2. **Frozen Accessibility & Default Theme Contract**:
   - `buildGymTheme(brightness)` **without** `palette:` must keep `GymColors.dark` (`0xFFFF3D00`) and `GymColors.light` (`0xFFCC2E00`) frozen so `test/accessibility_test.dart` WCAG AA checks stay green.
   - Live 4-color palettes (`Electric Mint`, `Coral Flame`, `Championship Gold`, `Sky Cyan`) flow through `gymPaletteProvider` (`mobile/lib/core/theme/gym_palette_provider.dart`) and automatically sync to Rive's shared global `GymViaTheme` ViewModel instance.
3. **Motion & Tactile Craft (Duolingo + Emil Kowalski)**:
   - Use `kGymViaEaseOut = Cubic(0.23, 1, 0.32, 1)` (`180–260ms`) across transitions, cards, and progress fills.
   - Wrap interactive cards/buttons/pills in `TactilePressable` (`scale: 0.96–0.97`, `140ms`, light/selection/medium haptics).
   - Respect `MediaQuery.disableAnimationsOf(context)` (Reduced Motion).
   - Use tabular figures (`FontFeature.tabularFigures()`) on all weights, reps, timers, dates, percentages, and counters.
   - Maintain `>= 48×48 dp` touch targets and **zero overflow at `200%` text scaling**.

---

## 2. Already Completed & Verified (PR 1 – PR 3)

### [x] PR 1 — Foundation: 4-Color Theme Engine, Rive Bridge & Shared UI Primitives
- **4-Theme System**: `mobile/lib/core/theme/gym_theme.dart` (`GymViaPalette` + additive `GymColors` tokens: `accentBright`, `accentSoft`, `accentDeep`, `accentHairline`) + `mobile/lib/core/theme/gym_palette_provider.dart`, wired in `mobile/lib/app/app.dart`.
- **Lean Rive Bundle & Preloaded Theme-Synced Bridge**:
  - `mobile/assets/rive/gymvia_animations.riv` + `rive: ^0.15.0` initialized in `mobile/lib/main.dart` and preloaded in `mobile/lib/app/app.dart`.
  - Complete test-safe widget suite in `mobile/lib/shared/rive/` (graceful Flutter fallbacks in unit tests where native Rive runtime isn't active).
- **Reusable Native Primitives** (`mobile/lib/shared/widgets/gymvia/`):
  - `TactilePressable` (`kGymViaEaseOut`), `GymViaCard`, `GymViaSegmentedPill`, `GymViaDeltaBadge` (exported via `gymvia_ui.dart`).
- **Tests**: `test/core/theme/gym_theme_test.dart`, `test/shared/rive/gymvia_rive_widgets_test.dart`, `test/shared/widgets/gymvia/gymvia_ui_test.dart`.

### [x] PR 2 + PR 2.1 — Shared Shell Header, Floating 5-Tab Pill Dock & Motion Polish
- `mobile/lib/features/shell/gymvia_shell_header.dart`: Rounded theme-accent **`G`** brand emblem (tap → Home) + cross-sliding section title (`GymVia`, `Progress`, `Transformation`, `Train`, `My Plan`, `AI Coach`, `Friends`, `Profile`) + live `RiveThemeOrbButton` + circular `Friends` & `Profile` buttons (`>= 48×48 dp`).
- `mobile/lib/features/shell/dashboard_bottom_navigation.dart`: Floating 5-tab frosted pill dock (`Home · Progress · Train · Plan · Coach`) with horizontally gliding active capsule (`AnimatedPositioned`, `240ms`), displaying **Train** visually while preserving `Key('dashboard-nav-Workout')` & `Semantics(label: 'Workout')`.
- `mobile/lib/features/shell/app_shell.dart`: 7-slot state-preserving animated stack (`220ms` bottom-up `+28px` rise + fade), live ambient theme-synced radial glow auras behind the canvas, and `CoachHubScreen` mounted directly as Tab 4 (`showBackButton: false`).
- `mobile/lib/features/plan/presentation/widgets/plan_screen_layout.dart`: Pinned compact Plan header above `ListView`.
- **Tests**: `test/features/shell/app_shell_navigation_test.dart` + full regression suite (**113/113 passing**).

### [x] PR 3 + PR 3.1/3.2 — Pixel-Faithful Transformation Studio + Mini Gimo
- `mobile/lib/features/progress/presentation/progress_screen.dart` & `metrics/progress_overview.dart`: Unified single-row top switcher `[ Progress | Transform ]` paired with `[ 4W | 8W | 12W ]` on Progress and `[ Side | Reveal ]` on Transform; removed redundant `PROGRESS` / `TRANSFORMATION` headings; transparent over shell glow auras.
- `mobile/lib/features/progress/presentation/transformation/`:
  - `transformation_view.dart`: 4-pose capsules (`Front · Back · Side · Flexed` → backend keys `'Front'`, `'Back'`, `'Left Side'`, `'Front Flexed'`), Scorecard above toolbar, 4-action bottom toolbar (`Reveal · Align · Natural/Bright/Studio+` + solid accent `Share`), live reactive slide-up Quick Check-In modal sheet.
  - `transformation_photo_comparison.dart`: Dashed accent empty upload cards (`+` circle), radial spotlight Before/After dark cards with bottom frosted stat glass + inline `Edit` pill, centered `<->` Swap circle, Align reticle, 3-mode Lighting matrices, Curtain Reveal with `15%..85%` stops + animated `Sweep`.
  - `transformation_delta_scorecard.dart`: Live mini `GimoMascotView(size: 46)` + `XX DAYS` pill + 3 equal tinted stat boxes (`BODY FAT`, `WEIGHT`, `FAT LOST`).
  - `transformation_photo_editor.dart`: Slide-up modal bottom sheet (`showModalBottomSheet`) matching `design/previews/04_editor_sheet_after.png` (`Before/After` toggle, `Upload / Replace Photo` Gallery/Camera + `Clear`, Date card `-1 wk / +1 wk` + presets, 2-column Weight & Body Fat % cards with `-0.5/+0.5` steppers + preserved `ValueKey` inputs, `Self-Score`, `Done · See Differences ✓`).
  - `transformation_share_poster_sheet.dart`: Floating dark obsidian poster dialog matching `design/previews/06_share_poster_modal.png` with `Save Collage Card` PNG export (`saveCollage`) + `Copy text summary`.
- **Tests**: `test/features/progress/transformation_studio_test.dart`, `test/transformation_photo_test.dart`, `test/progress_screen_test.dart`, `test/accessibility_test.dart` (**62/62 passing**, `flutter analyze` **0 issues**).

---

## 3. Remaining PRs To Complete Full Design Adaptation

### [ ] PR 4 — Core Tabs & Onboarding (`home/`, `plan/`, `coach/`, `onboarding/`)
> **Visual & Rive References**:
> - Home, Plan, Coach: `design/screens/app_shell.rml`
> - Onboarding & Auth: `design/screens/onboarding_flow.rml`, `design/screens/auth_flow.rml`
> - Reusable Rive components already ready: `GimoMascotView`, `RiveFocusMusclesBody`

Recommended split (can be 1 PR or 2 smaller PRs — **PR 4A: Home + Plan**, **PR 4B: Coach + Onboarding**):

1. **Home Tab (`mobile/lib/features/home/presentation/`)**:
   - Compact hero row: Greeting + date subtitle + glowing Amber **Streak Flame pill** + clickable circular **Mini `GimoMascotView`** (`54×54`, flexes on tap!).
   - **Today's Workout Hero Card** (`today_workout_card.dart`): `GymViaCard(highlighted: true, radius: 24)`, soft `TODAY'S WORKOUT` badge + live set count (`tnum`), crisp title/exercise summary, full-width tactile primary CTA (`Start <Workout> →`) with subtle bottom depth lip.
   - **Synced Focus Muscles Card**: Embed live **`RiveFocusMusclesBody`** (`mobile/lib/shared/rive/rive_focus_muscles_body.dart`) synced to the user's focus muscle groups alongside priority summary + `Tune →` chip.
   - **Weekly Bento Row** (`weekly_bento_row.dart`, `this_week_activity_card.dart`, `consistency_card.dart`): Crisp 2-column `GymViaCard` bento (Volume sparkline + 7-day activity bars using live `colors.accent`).
   - **Achievements & Quick Coach Strip** (`achievement_badges_card.dart`): Theme-synced progress bar + 1-tap `Ask Coach →` launcher.
   - **Keep transparent over shell glow auras** (`Material(type: MaterialType.transparency)` instead of opaque `Scaffold` background where appropriate).
   - **Preserve & Verify Tests**: `test/home_tab_test.dart`, `test/home_page_test.dart`, `test/home_muscle_map_test.dart`, `test/achievement_badges_test.dart`, `test/accessibility_test.dart`.

2. **Plan Tab (`mobile/lib/features/plan/presentation/`)**:
   - Upgrade **7-Day Weekly Strip** (`plan_week_strip.dart`): Pill-shaped day tiles (`M–S`) with active theme-accent pill + dot indicators for scheduled workouts, smooth `Cubic(0.23, 1, 0.32, 1)` morphing.
   - Upgrade **Workout Focus Card** (`plan_focus_card.dart`) & calm **Recovery Day Card** (`plan_recovery_row.dart`) using `GymViaCard` + `TactilePressable` CTAs (`Start`, `Move`, `Cancel`).
   - Upgrade **Joint Workout Buddy Card** (`joint_workout_cards.dart`): 1-tap tactile `Invite / ✓ Invited` pill matching `app_shell.rml`.
   - Upgrade **Monthly Calendar** (`plan_calendar_screen.dart`, `plan_month_calendar.dart`) to use live `colors.accent` / `colors.accentSoft` tokens.
   - **Preserve Keys & Tests**: `plan-open-calendar`, `plan-day-YYYY-M-D`, `schedule-back`, `calendar-previous-month`, `calendar-next-month`, `calendar-today`, `See All`; run `test/plan_schedule_flow_test.dart`, `test/plan_create_program_prompt_test.dart`, `test/joint_workout_test.dart`, `test/accessibility_test.dart`.

3. **Coach Tab (`mobile/lib/features/coach/presentation/`)**:
   - Upgrade `coach_hub_screen.dart`: Compact **Gimo AI Header** with live mini `GimoMascotView` + synced Vibe badge (`HYPE / CHILL / STRICT MODE`) + **2×2 Coach Hub Grid** (`Log Workouts` Gold, `Build Program` Live Theme Accent, `Nutrition` Coral, `Insights` Sky Cyan) with subtle diagonal shimmer sweep animation + 1-tap **Instant Prompt** strip.
   - Upgrade `coach_chat_screen.dart`: Theme-tinted user bubbles, crisp white AI reply cards with `colors.accentHairline` border, tactile quick-prompt chips, and clean 1-tap `Start Suggested Workout →` CTA.
   - **Preserve & Verify Tests**: `test/four_purpose_coach_test.dart`, `test/coach_program_review_test.dart`, `test/accessibility_test.dart`.

4. **Onboarding & Entry (`mobile/lib/features/onboarding/presentation/` + optional `auth/`)**:
   - Match the zero-bloat visual polish of `design/screens/onboarding_flow.rml`:
     - Goal selection dynamically updates `gymPaletteProvider` live (`Electric Mint / Coral Flame / Championship Gold / Sky Cyan`) + reacts with `GimoMascotView`!
     - Focus Muscles step embeds interactive **`RiveFocusMusclesBody`** + Coach Vibe selector (`Hype / Chill / Strict`).
     - Crisp `TactilePressable` chips, steppers, progress bar (`Cubic(0.23, 1, 0.32, 1)`), and final `Plan Ready!` celebration preview.
   - **Preserve & Verify Tests**: `test/onboarding_refactor_test.dart`, `test/welcome_test.dart`, `test/email_verification_test.dart`, `test/goals_preferences_test.dart`, `test/accessibility_test.dart`.

---

### [ ] PR 5 — Gamified Active Workout Logger (`mobile/lib/features/workouts/presentation/`)
> **Visual & Rive References**:
> - `design/scene.rml`, `design/components/workout/set_check_button.rml`, `rest_timer.rml`, `celebration_overlay.rml`, `set_row.rml`
> - Reusable Rive widgets already built & tested:
>   - `RiveSetCheckButton` (`mobile/lib/shared/rive/rive_set_check_button.dart`)
>   - `RiveRestTimerCard` (`mobile/lib/shared/rive/rive_rest_timer_card.dart`)
>   - `RiveCelebrationOverlay` & `RiveGreenSpinOverlay` (`mobile/lib/shared/rive/rive_celebration_overlay.dart`)
>   - `GimoMascotView` (`mobile/lib/shared/rive/gimo_mascot_view.dart`)

Key deliverables:
1. **Workout Hub & Program Library**: Apply `GymViaCard`, `GymViaSegmentedPill`, `TactilePressable`, live 4-color accents, and clean empty states.
2. **Active Workout Logger**:
   - Compact top bar (`<` back pill + live set/volume tabular counter) + **3-star milestone progress bar** (stars pop at `33% / 66% / 100%` with haptics).
   - **Gimo Coach Banner**: Mini `GimoMascotView` reacting live to set completion (`flexSignal++`), resting (`GimoPose.rest`), and heavy PR weights (`heavyPrSignal++` + golden `PR WEIGHT!` `GymViaDeltaBadge`).
   - **Live `RiveRestTimerCard`**: Synced directly to Flutter's real rest countdown timer (`secondsRemaining`, `totalSeconds`, automatic Amber `GET READY!` pulse on final 5 seconds).
   - **Native Set Rows + `RiveSetCheckButton`**: Weight/rep steppers (`TactilePressable`, `tnum`) + animated spring checkmark burst (`RiveSetCheckButton`) with `HapticFeedback.mediumImpact()`.
   - **Workout Completion**: Trigger **`RiveCelebrationOverlay`** + XP / set / volume / PR summary modal when finishing a session!
3. **Preserve Keys & Verify Tests**: `workout-hub-log`, `test/manual_workout_entry_test.dart`, `test/workout_logging_disposal_test.dart`, `test/offline_workout_delete_test.dart`, `test/planned_sync_regressions_test.dart`, `test/whole_product_integration_test.dart`, `test/accessibility_test.dart`.

---

### [ ] PR 6 — Gamified Progress Studio + Existing Radar Slot (`mobile/lib/features/progress/presentation/metrics/` & `workout_history/`)
> **Visual & Rive References**:
> - `design/components/progress/progress_studio.rml`
> - **8 Verified Reference Screenshots already in repo**: `design/previews/pr_01_overview_mint_8w.png` through `design/previews/pr_08_session_detail_sheet.png`!

Key deliverables:
1. **Sub-Tab Switcher**: Add the sleek `Overview | PRs & History` capsule toggle right below the already-unified `[ Progress | Transform ]  [ 4W | 8W | 12W ]` top row (`design/previews/pr_01_overview_mint_8w.png` & `pr_03_prs_history_gold_kg.png`).
2. **Overview View (`progress_overview.dart`)**:
   - **Mascot Hero Volume Card**: Left `GimoMascotView` (tap to flex!) + `8-WEEK VOLUME` pill + solid accent `+XX%` delta badge + bold headline (`+2.4k kg stronger!`) + W1 vs NOW animated horizontal bars → taps open existing `progress-volume-detail-sheet`!
   - **Bento Metric Grid**:
     - Left tall card: **Sessions** (`4 /week`, `+1/wk` badge, 5-bar spark chart, streak subtitle) → opens `progress-sessions-detail-sheet` (`Key('progress-sessions-chart')`).
     - Right top card: **Rep Power** (`W | BW` mini toggle, tabular reps, delta badge) → opens `Key('progress-bodyweight-card')`.
     - Right bottom card: **Body Weight** (current weight + delta pill + clean mini line preview) → opens `Key('progress-body-weight-card')`.
   - **Reserved Radar Slot Card**: Drop the **existing `ProgressMuscleRadar`** (`progress_muscle_radar.dart`) cleanly into the styled `GymViaCard` (`Key('progress-muscle-radar-card')`, `Key('progress-muscle-map-preview')`, `Full Map >` button → opens `MuscleMapScreen`) — do NOT rewrite the radar math, just style its card container and mode switch to match `pr_01_overview_mint_8w.png`!
   - **Consistency Milestone Bar**: Compact bottom XP/workout milestone strip (`GymViaCard` + gold star + progress fill).
3. **PRs & History View (`progress_record_widgets.dart`, `workout_history_card.dart`)**:
   - Exercise PR cards with live `kg | reps` pill toggle, clean `MiniChartPainter` sparklines, and existing detail bottom sheets (`progress-exercise-record-sheet`).
   - Workout History timeline cards + amber pending-sync banner (`pr_04_prs_history_sky_reps_pending.png`).
4. **Preserve & Verify Tests**: `test/progress_screen_test.dart`, `test/progress_formatters_test.dart`, `test/exercise_record_selection_test.dart`, `test/muscle_radar_regions_test.dart`, `test/accessibility_test.dart`.

---

## 4. Re-Exporting Rive Animations (Only If `.rml` Changes)

`mobile/assets/rive/gymvia_animations.riv` is **already compiled and committed**. You do **not** need Rive CLI installed to build PR 4, PR 5, or PR 6!

If you ever tweak an animation under `design/components/`, re-export cleanly with:
```powershell
.\design\export_flutter_riv.ps1 -CopyToFlutter
```

---

## 5. Verification Command Checklist (Run Before Every PR)

```powershell
cd mobile
flutter analyze
flutter test
```

Minimum targeted regression suites per PR:
- **PR 4**: `flutter test test/home_tab_test.dart test/home_page_test.dart test/plan_schedule_flow_test.dart test/four_purpose_coach_test.dart test/onboarding_refactor_test.dart test/welcome_test.dart test/accessibility_test.dart`
- **PR 5**: `flutter test test/manual_workout_entry_test.dart test/workout_logging_disposal_test.dart test/offline_workout_delete_test.dart test/whole_product_integration_test.dart test/accessibility_test.dart`
- **PR 6**: `flutter test test/progress_screen_test.dart test/transformation_photo_test.dart test/features/progress/transformation_studio_test.dart test/muscle_radar_regions_test.dart test/accessibility_test.dart`

---

## 6. Copy-Paste Starter Prompt for a New AI Chat / Teammate's Computer

Paste this directly into a fresh chat after pulling `refactor/theme-update`:

```text
We are continuing the GymVia Flutter + Rive redesign on branch `refactor/theme-update`.

1. First read `design/GITHUB_ISSUE_HANDOFF.md` and `design/DESIGN_SYSTEM.md` in the repo root.
2. Also inspect `design/data/theme_tokens.rml` and the visual previews in `design/previews/` (`01..06_*.png`, `pr_01..08_*.png`).
3. PR 1 (4-theme engine + preloaded Rive bridge + GymVia UI primitives), PR 2 (floating 5-tab pill dock + shell header + ambient glow + bottom-up tab transitions), and PR 3 (pixel-faithful Transformation Studio + mini Gimo + slide-up Quick Check-In + Share Poster) are ALREADY complete and passing.
4. Respect all architecture guardrails in `design/GITHUB_ISSUE_HANDOFF.md` (never break `data/`, `domain/`, `core/sync/`, `core/storage/`, frozen default `GymColors.dark`/`light`, `>= 48dp` touch targets, or `200%` text scaling).
5. Use `/plan` to inspect the existing Flutter files and propose a detailed implementation plan for **PR 4 (Home, Plan, Coach, Onboarding)** — or ask me which PR (PR 4, PR 5, or PR 6) to start first!
```
