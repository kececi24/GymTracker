# GymVia mobile redesign: visual checks for issue #143

These are Flutter renders of the actual app widgets with synthetic local fixtures, not design mockups, production accounts or phone screenshots. Loading, sync and account-owner transitions are also tested; the images alone cannot establish those behaviors.

| Screen | What the capture shows |
| --- | --- |
| [Home](home-electricMint-light.png) | Electric Mint, light, 200% text: the greeting, streak and scheduled workout use real widgets and fixture values. |
| [Plan](plan-coralFlame-dark.png) | Coral Flame, dark, 200% text: week selection and the expandable calendar. |
| [Workout logger](workout-logger.png) | Electric Mint, light: one of three sets checked, 480 kg·reps, a PR against seeded history and 55 seconds left. This capture rendered the bundled Rive file on the Linux CPU renderer. |
| [Progress overview](progress-overview.png) | Electric Mint, light: the period selector, training summary, Gimo, and actionable metric cards. |
| [PRs & History](progress-history.png) | Same seeded workouts: the records view and training history. |

Home and Plan use a 360 × 840 logical viewport; the other captures use 390 × 844. Home, Plan and Progress are ordinary Flutter test renders, so their Rive wrappers use the supported fallback. No physical device rendering, GPU performance or manual TalkBack/VoiceOver run is implied.

To exercise the palette/brightness and large-text regressions from `mobile/`:

```sh
flutter test test/core_tabs_gymvia_test.dart test/features/workouts/live_workout_redesign_test.dart test/progress_screen_test.dart
# Optional: save all eight Home/Plan palette and brightness variants.
flutter test --dart-define=GYMVIA_CAPTURE_DIR=/absolute/path/to/output test/core_tabs_gymvia_test.dart
```

For the binary asset smoke, use the Rive setup documented in [the mobile README](../../../mobile/README.md), then run:

```sh
flutter test tool/rive/native_bundle_test.dart tool/rive/live_workout_native_test.dart
```
