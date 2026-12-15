# Accessibility review and setup validation evidence

[WBS-11.5](../../docs/Project_Plan.md) · FR-22, FR-25, FR-26 · NFR-06

## Scope and method

The review covered the five primary Android flows: authentication/onboarding,
dashboard, workout logging, progress/history, and AI plan/goal review. Profile
and Goals & Preferences were included because they host theme, reminder, and
privacy controls used by those flows.

- Viewport: 390 x 844 logical pixels (Android-first phone), text scale 1.0 and
  2.0.
- Automated checks: [`mobile/test/accessibility_test.dart`](../../mobile/test/accessibility_test.dart)
  (9 tests) measures WCAG contrast, renders the primary flows at 200% text
  scaling, asserts semantics labels, and measures 48 dp targets.
- Manual review: code inspection of every custom `InkWell`, `IconButton`, and
  chip used by the primary flows, plus the existing widget tests.
- Environment: Garuda Linux 7.2.11, Flutter 3.47.2 / Dart 3.13.2 locally,
  Flutter 3.47.9 / Dart 3.13.7 (the CI resolution of `3.47.x`) for the
  formatting checks, Docker 29.9.2 / Compose 5.6.1, Android SDK 36, JDK 21.

Tested revision: `4868bbd945af1fe91e7e8ac57722fde00e2dc59f` (`main`) plus the
`feat/WBS-11.5` working tree.

## Contrast checklist (WCAG 2.1 AA, 4.5:1 normal text)

Ratios are computed from `Color.computeLuminance()` against the darkest and
lightest surfaces the token is drawn on. Radar labels are measured after alpha
blending onto the card colour, as they are painted.

| Token | Dark theme (page / card) | Light theme (page / card) |
| --- | --- | --- |
| `text` | 17.96 / 16.24 | 14.48 / 18.32 |
| `muted` | 6.73 / 6.09 | 5.47 / 6.92 |
| `accent` | 5.74 / 5.19 | 4.70 / 5.94 |
| `electric` | 13.23 / 11.97 | 4.90 / 6.20 |
| `purple` | 5.14 / 4.65 | 5.08 / 6.42 |
| `green` | 8.93 / 8.08 | 4.76 / 6.02 |
| `amber` | 9.48 / 8.57 | 5.07 / 6.41 |
| `peach` | 8.80 / 7.96 | 4.78 / 6.04 |
| `onAccent` on `accent` | 5.62 | 5.94 |
| Radar labels (blended, on card) | 9.31 | 6.70 |

Changes made to reach AA:

- Dark `muted` raised from `#6B6B88` (3.58–3.88:1) to `#9292AE` (6.73 / 6.09).
- Light `muted` raised to `#58586E` (5.47 / 6.92); light `accent` to
  `#BE2B00`, `electric` to `#0A6B78`, `green` to `#127236`, `amber` to
  `#AA3807`, `peach` to `#A8430F`, and `purple` to `#7433DE`.
- Radar labels raised from 30%/38% alpha to 70% alpha.
- Added `GymColors.onAccent` and mapped it to `ColorScheme.onPrimary`. White
  text on the dark-theme orange accent was only 3.55:1 (large-text only); the
  dark foreground is 5.62:1. All accent-filled controls (auth submit, home
  start/invite, plan schedule/start, progress chips, workout sets, coach send,
  transformation tabs, library actions) now use `onAccent`.

## 200% text-scaling checklist

`TextScaler.linear(2.0)` was applied to the whole app with rich fake data
(scheduled session, invitations, weekly trends, eight progress periods,
exercise metrics, history, and a loaded workout program). No exceptions or
`RenderFlex` overflows were reported on Entry, Sign-in, Home, Progress,
Workout library, Workout detail, loaded workout, Plan, Profile, or Goals &
Preferences.

Defects fixed:

- Bottom navigation bar height now scales with text instead of clipping labels.
- Home `Wrap` header, Progress detail header, and Workout header now wrap or
  flex instead of overflowing.
- Plan weekly strip changed from a fixed-width horizontal list to a seven-cell
  `Row`, and its strip/calendar controls grow with text.
- Profile header height and theme buttons scale; theme buttons stack icon and
  label.
- Workout program cards grow from a 214 dp minimum instead of a fixed height.
- Workout set chips scale their horizontal strip, and the current-workout label
  wraps.
- Auth, plan start/schedule, and transformation controls grow instead of using
  fixed 41–44 dp heights.

## Labelling checklist

- Bottom navigation items expose `Semantics(button: true, selected: …,
  label: 'Home' | 'Progress' | 'Workout' | 'Plan' | 'Profile')` with
  `excludeSemantics: true`, so TalkBack reads one clean label per destination.
- Back controls are labelled: `Back to workouts` (library), `Back to workout`
  (coach chat), `Back to progress` (progress detail), and the existing
  `Back`/`Close` tooltips on auth screens.
- Icon-only actions keep tooltips: rename workout, close set editor, previous
  and next month, period chips, AI insight, and library launcher.
- The automated test asserts the five navigation labels and the library back
  label are present in the semantics tree.

## 48 dp target checklist

Measured with `tester.getSize` at text scale 1.0:

| Control | Result |
| --- | --- |
| Bottom navigation destinations | ≥ 48 x 48 |
| Entry create-account / sign-in actions | ≥ 48 high |
| Plan calendar launcher, previous/next month, Today | ≥ 48 x 48 |
| Workout library launcher, back, Explore, category filters | ≥ 48 |
| Progress PROGRESS/TRANSFORMATION switch, period chips, detail back | 48 high / 48 x 48 |
| Plan schedule and start buttons | minimum 48 high |
| Profile theme buttons | minimum 44 high with 6 dp padding (48 tap area) |
| Coach chat back, send, and prompt chips | 48 x 48 / 48 high |
| Transformation view tabs, view toggle, photo edit, export | 48 high / 48 x 48 |

Fixes made: progress detail back 40 → 48; period chips no longer compact;
progress view switch 42 → 48; plan icon buttons default 43 → 48; month arrows
38 → 48; calendar grid rows 38 → 48; Today and schedule/start buttons gained
48 dp minimums; workout library 42 → 48, filters 39 → 48; coach chat 44 → 48,
prompt chips 46 → 48; transformation tabs, inputs, view toggle, photo edit, and
export button 34–42 → 48. The global theme now sets `minimumSize: Size(48, 48)`
for filled, outlined, text, and icon buttons.

## Clean setup reproduction

A fresh filesystem copy of the working tree was created at
`/tmp/opencode/gymtracker-wbs115` with Git metadata, build outputs, `.env`, and
the gitignored Firebase files removed. The documented setup was then followed
from that copy.

### Backend (Docker Compose)

```sh
cp .env.example .env
docker compose up --build -d
curl --fail --retry 15 --retry-all-errors http://localhost:8080/health
curl --fail http://localhost:8080/openapi/v1.json
docker compose down -v
```

Succeeded on retry (the first attempt was reset by the registry while pulling
the .NET SDK image at ~194/197 MB). `docker compose up --build -d` built the
API image, started PostgreSQL (healthy) and the API, `GET /health` returned
`{"status":"ok"}`, and `GET /openapi/v1.json` returned the OpenAPI 3.1.1
document for GymTracker.Api. `docker compose down -v` removed the containers,
network, and volume cleanly. Only the documented `cp .env.example .env` step
was required.

### Mobile (Flutter)

```sh
cd mobile
cp tool/firebase/firebase_options.ci.dart lib/firebase_options.dart
cp tool/firebase/google-services.ci.json android/app/google-services.json
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

The two Firebase files are replaced with the inert CI placeholders, matching
the documented requirement to restore locally generated configuration before
analysis or build.

Succeeded. `flutter pub get --enforce-lockfile` resolved entirely from the
committed `pubspec.lock`; `dart format --output=none --set-exit-if-changed`
reported 0 changed files; `flutter analyze` reported no issues; `flutter test`
reported all 119 tests passing; and `flutter build apk --debug` produced
`build/app/outputs/flutter-apk/app-debug.apk` (171 MB). The only manual steps
were copying the two inert Firebase placeholders documented for CI; no other
undocumented setup was required.

`mobile/pubspec.yaml` declares `sdk: ^3.13.0` and `flutter: ^3.47.0`, matching
`mobile/pubspec.lock` (`dart: >=3.13.0`, `flutter: >=3.47.0`) and CI. The Dart
formatter picks its style from the declared language version, so a `^3.12.0`
declaration wraps long string assignments that language 3.13 keeps on one line
and fails CI's format gate. With language 3.13, both Dart 3.13.2 and 3.13.7
report 0 changed files.

## Limitations

- Live Firebase/Google sign-in, App Check, and FCM delivery were not exercised
  because project credentials and a registered debug fingerprint are not
  available on this host. The clean build uses the same inert placeholders as
  CI, and the widget tests use the fake auth repository.
- The .NET SDK is not installed on this host, so the backend was validated
  through the documented Docker Compose path (image build, migration on startup,
  health, and OpenAPI) rather than `dotnet test`. Backend regression evidence
  remains under WBS-11.6.
- TalkBack traversal was reviewed from the semantics tree and labels, not on a
  physical device.
- `mobile/test/whole_product_integration_test.dart` failed at the friends step
  on this branch and on an untouched `main` checkout (`4868bbd`): the
  first-visit "Allow incoming friend requests?" prompt opened over the
  "Add friend" action and the test never answered it. The test was written
  against the pre-privacy UI and also tapped a since-removed "Sharing" label.
  It now answers the point-of-use prompt, opens the current `Share` action
  (`workout-share-button`) and continues past the sharing explanation, and
  scrolls the friends list before asserting rows that sit below the fold.
  `flutter test` then reports 119/119 passing on this branch.

## Acceptance decision

The primary flows meet the contrast, 200% text-scaling, labelling, and 48 dp
target checklist, and the documented setup reproduces from a clean copy. The
two environment limitations above are recorded rather than treated as defects.
