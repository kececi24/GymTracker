# WBS-11.5 accessibility review and setup validation

## Goal & WBS / Issue reference

Complete the accessibility checklist review of the primary Android flows and
validate that the documented local setup reproduces on a clean copy.

- WBS activity: `WBS-11.5` in `docs/Project_Plan.md`
- Requirements: FR-22, FR-25–FR-26; NFR-06
- Acceptance from the plan: primary flows meet the contrast, text-scaling,
  labelling and 48 dp target checklist; another member reproduces the setup
  instructions.

## Scope & Non-goals

In scope:

- Review the five primary flows: authentication/onboarding, dashboard,
  workout logging, progress/history, and AI planning review.
- Add Flutter checks for WCAG contrast, 200% text scaling, semantics labels,
  and 48 dp touch targets where they can be measured.
- Fix low-risk accessibility defects found by the review.
- Run the documented backend and mobile setup from a clean copy and record
  exact commands, environment, and outcomes.
- Record evidence under `docs/evidence/`.

Non-goals:

- New features, backend contracts, or schema changes.
- Live Firebase/Google sign-in validation without project credentials.
- Deep accessibility audit with external participants (the plan budgets a
  checklist review only).

## Architecture & Key Decisions

- Contrast is checked in a unit test against `GymColors` and WCAG 2.1 AA
  ratios (4.5:1 normal text, 3:1 large text/UI components).
- Text scaling and target-size checks use widget tests at 390x844 with
  `TextScaler.linear(2.0)`, matching the primary Android viewport.
- Palette changes keep the existing brand identity but adjust the lowest
  contrast tokens; button foregrounds are chosen explicitly instead of
  assuming white on orange.
- Setup validation uses a filesystem copy of the working tree plus a fresh
  Compose project and volume, so no Git mutation is required.

## Discoveries & Blockers

- Preflight 2026-12-11: Flutter 3.47.2 / Dart 3.13.2, Docker 29.9.2 /
  Compose 5.6.1, Android SDK 36; `.NET` SDK is absent, so the documented
  Docker Compose path is the reproducible backend setup on this host.
- `README.md` said Flutter 3.44.0 while CI pins `3.47.x`; corrected to
  `3.47.x`.
- Initial contrast calculation: dark `muted` was 3.58–3.88:1, light `accent`
  3.88–4.29:1, light `electric` 4.00:1, light `peach` 3.03:1, and the radar
  labels 2.57:1 (dark) / 2.40:1 (light). These missed AA.
- White text on the dark-theme accent was 3.55:1, so the accent uses
  `GymColors.onAccent` (`#080810` dark, `#FFFFFF` light).
- CI `dart format` failed on `goals_preferences_screen.dart` and
  `progress_screen.dart`: the formatter style follows `environment.sdk`, and
  `^3.12.0` wraps long string assignments that language 3.13 keeps inline.
  `pubspec.lock` already required Dart >=3.13.0 and Flutter >=3.47.0, so
  `pubspec.yaml` was stale; it now declares `^3.13.0` / `^3.47.0` (matching
  `main` and CI). Both Dart 3.13.2 and 3.13.7 report 0 changed files.
- Re-application 2026-12-15: the pushed work had been reverted on the branch
  during the `main` release merge (`4868bbd`). The original delta
  (`71fc0a0..27f4f38`) was re-applied onto `main` with a 3-way merge; where
  `main` had independently improved a control (48 dp `ConstrainedBox`, `Wrap`
  headers, segmented period chips, `activeFill` chips) `main`'s layout was
  kept and only the AA colour/semantics changes were ported. `main`'s darker
  light `muted` (`#58586E`, 5.47:1) and dark `muted` (`#9292AE`, 6.73:1) are
  kept; this work's AA-passing light `accent`/`electric`/`purple`/`green`/
  `amber`/`peach` are kept because `main`'s values are 3.94–4.51:1 on `page`.
- `mobile/test/whole_product_integration_test.dart` failed at the friends step
  on unmodified `main` too (first-visit friend-request prompt blocks "Add
  friend"), and it still tapped the pre-privacy "Sharing" label. The test now
  answers the prompt, uses the current `workout-share-button` action, continues
  past the sharing explanation, and scrolls the friends list before asserting
  below-the-fold rows; the suite is 119/119 green on this branch. This also
  clears the CI `android` job failure that the earlier revision produced.

## Validation Plan & Evidence

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Clean setup validation (from a copied tree):

```bash
cp .env.example .env
docker compose up --build -d
curl --fail --retry 15 --retry-all-errors http://localhost:8080/health
curl --fail http://localhost:8080/openapi/v1.json
docker compose down -v
```

Mobile setup from the same copy:

```bash
cd mobile
cp tool/firebase/firebase_options.ci.dart lib/firebase_options.dart
cp tool/firebase/google-services.ci.json android/app/google-services.json
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --debug
```

Evidence: `docs/evidence/WBS-11.5-accessibility-setup.md`.

## Remaining Work

- [x] Add contrast, text-scaling, semantics and target-size checks.
- [x] Fix accessibility defects found by the checks.
- [x] Finish the clean backend Compose validation: build succeeded on retry
      (first pull reset by registry), `/health` ok, OpenAPI served,
      `docker compose down -v` clean.
- [x] Reproduce the clean mobile setup: pub get --enforce-lockfile, format,
      analyze, 119/119 tests, debug APK built.
- [x] Align `whole_product_integration_test.dart` with the point-of-use
      privacy prompts and the current share action so the CI `flutter test`
      gate passes.
- [x] Record final evidence outcome and update `current_plan.md`.
