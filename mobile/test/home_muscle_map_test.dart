import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/home/presentation/details/muscle_focus_detail_screen.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/progress/domain/progress_repository.dart';
import 'package:gymtracker/features/workouts/domain/exercise_targets.dart';
import 'package:gymtracker/shared/training/details/target_exercises_screen.dart';
import 'package:gymtracker/shared/training/muscle_map_screen.dart';
import 'package:gymtracker/shared/training/widgets/body_map_visual.dart';
import 'package:gymtracker/shared/training/widgets/radar_chart.dart';

import 'support/home_fixtures.dart';
import 'support/test_harness.dart';

void main() {
  test('BodyMapVisual maps statuses to expected colors and leaves decorative paths unmapped', () {
    final startingColors = BodyMapVisual.colors(sampleStartingMap);
    expect(startingColors['chest'], BodyMapVisual.red);
    expect(startingColors['quadriceps'], BodyMapVisual.red);
    expect(startingColors['upper-back'], BodyMapVisual.red);

    final restingColors = BodyMapVisual.colors(sampleRestingMap);
    expect(restingColors['chest'], BodyMapVisual.rest);
    expect(restingColors['abs'], BodyMapVisual.rest);

    final activeColors = BodyMapVisual.colors(sampleActiveMap);
    expect(activeColors['trapezius'], BodyMapVisual.rest);
    expect(activeColors['chest'], BodyMapVisual.red);
    expect(activeColors['deltoids'], BodyMapVisual.yellow);
    expect(activeColors['biceps'], BodyMapVisual.green);
    expect(activeColors['triceps'], BodyMapVisual.green);
    expect(activeColors['forearm'], BodyMapVisual.green);
    expect(activeColors['abs'], BodyMapVisual.rest);
    expect(activeColors['quadriceps'], BodyMapVisual.yellow);

    for (final decorative in const [
      'head',
      'hair',
      'neck',
      'knees',
      'hands',
      'ankles',
      'feet',
    ]) {
      expect(activeColors.containsKey(decorative), isFalse);
    }
  });

  testWidgets('map entry points retain navigation callbacks', (tester) async {
    var opens = 0;
    await pumpHome(tester, onOpenMuscleMap: () => opens++);
    await revealHomeMap(tester);
    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pump();
    expect(opens, 1);

    await returnHomeToTop(tester);
    final card = find.byKey(const Key('muscle-focus-card'));
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(opens, 1);
    expect(find.byKey(const Key('muscle-focus-detail-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('muscle-focus-detail-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('muscle-focus-detail-screen')), findsNothing);
  });

  testWidgets('home shows the supplied body map view without gender controls', (
    tester,
  ) async {
    var opens = 0;
    await pumpHome(
      tester,
      onOpenMuscleMap: () => opens++,
      bodyGender: BodyGender.female,
    );

    await revealHomeMap(tester);
    MuscleMap frontMap() => tester.widget<MuscleMap>(
      find.byKey(const Key('home-muscle-map-front')),
    );
    MuscleMap backMap() =>
        tester.widget<MuscleMap>(find.byKey(const Key('home-muscle-map-back')));

    expect(frontMap().gender, BodyGender.female);
    expect(backMap().gender, BodyGender.female);
    expect(opens, 0);
    expect(find.byKey(const Key('home-muscle-map-gender-male')), findsNothing);
    expect(
      find.byKey(const Key('home-muscle-map-gender-female')),
      findsNothing,
    );

    final femaleFrontRect = tester.getRect(
      find.byKey(const Key('home-muscle-map-front')),
    );
    final femaleBackRect = tester.getRect(
      find.byKey(const Key('home-muscle-map-back')),
    );
    expect(femaleFrontRect.top, closeTo(femaleBackRect.top, 0.5));
    expect(femaleFrontRect.height, closeTo(femaleBackRect.height, 0.5));
    expect(femaleFrontRect.height, closeTo(405.12, 1.0));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'home has no overflow at 320x568 with SafeArea inset in ${brightness.name} mode',
      (tester) async {
        await pumpHome(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          topInset: 48,
          summary: sampleHomeSummary,
          pendingSyncCount: 1,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byKey(const Key('home-screen')),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'expanded muscle map has no overflow at 320x568 in ${brightness.name} mode',
      (tester) async {
        await _pumpExpandedMap(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          data: sampleActiveMap,
        );
        expect(find.byType(MuscleMap), findsOneWidget);
        expect(find.text('Start / Low'), findsOneWidget);
        expect(find.text('Rest'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'expanded muscle map keeps its supplied view while switching sides',
    (tester) async {
      await _pumpExpandedMap(
        tester,
        data: sampleActiveMap,
        bodyGender: BodyGender.female,
      );

      MuscleMap currentMap() =>
          tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(currentMap().side, BodySide.front);
      expect(currentMap().gender, BodyGender.female);

      await tester.tap(find.byKey(const Key('muscle-map-control-back')));
      await tester.pumpAndSettle();
      expect(currentMap().side, BodySide.back);

      expect(currentMap().gender, BodyGender.female);
      expect(find.byKey(const Key('muscle-map-control-male')), findsNothing);
      expect(find.byKey(const Key('muscle-map-control-female')), findsNothing);
    },
  );

  testWidgets('body-map muscle taps still open a target after list removal', (
    tester,
  ) async {
    await _pumpExpandedMap(
      tester,
      data: const BodyMapData(
        hasWorkoutHistory: true,
        groups: [BodyMapGroup('Chest', 3, 'low', targetId: 'chest')],
      ),
    );
    expect(find.byKey(const Key('map-target-chest')), findsNothing);

    final map = tester.widget<MuscleMap>(find.byType(MuscleMap));
    expect(map.onMuscleTap, isNotNull);
    map.onMuscleTap!('chest');
    await tester.pumpAndSettle();
    final targetScreen = find.byType(TargetExercisesScreen);
    expect(targetScreen, findsOneWidget);
    expect(
      tester.widget<TargetExercisesScreen>(targetScreen).target.targetId,
      'chest',
    );
  });

  testWidgets('expanded map places profile measurements around the figure', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await _pumpExpandedMap(
      tester,
      data: sampleActiveMap,
      profileName: 'Efe Aytemur',
      heightCm: 180,
      weightKg: 78.5,
    );

    expect(find.text('Efe'), findsOneWidget);
    expect(find.text('Efe Aytemur'), findsNothing);
    expect(find.text('180 cm'), findsOneWidget);
    expect(find.text('78.5 kg'), findsOneWidget);
    final map = tester.getRect(find.byType(MuscleMap));
    final ruler = tester.getRect(
      find.byKey(const Key('muscle-map-height-ruler')),
    );
    final weight = tester.getRect(find.byKey(const Key('muscle-map-weight')));
    final screenWidth = tester.view.physicalSize.width;
    expect(map.center.dx, closeTo(screenWidth / 2, 1));
    expect(ruler.left, greaterThanOrEqualTo(map.right));
    expect(ruler.right, closeTo(screenWidth - 16, 1));
    expect(ruler.center.dy, closeTo(map.center.dy, 1));
    expect(ruler.bottom, closeTo(map.bottom, 1));
    expect(weight.top, greaterThan(map.bottom));
    expect(weight.center.dx, closeTo(map.center.dx, 1));
    final weightDecoration =
        tester
                .widget<Container>(find.byKey(const Key('muscle-map-weight')))
                .decoration!
            as BoxDecoration;
    final heightDecoration =
        tester
                .widget<Container>(find.byKey(const Key('muscle-map-height')))
                .decoration!
            as BoxDecoration;
    expect(weightDecoration.borderRadius, heightDecoration.borderRadius);
    expect(weightDecoration.border, heightDecoration.border);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded map uses feet and pounds for a US region', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await _pumpExpandedMap(
      tester,
      data: sampleActiveMap,
      profileName: 'Alex',
      heightCm: 180,
      weightKg: 78,
    );

    expect(find.text('5 ft 11 in'), findsOneWidget);
    expect(find.text('172 lb'), findsOneWidget);
    expect(find.text('180 cm'), findsNothing);
    expect(find.text('78 kg'), findsNothing);
  });

  testWidgets(
    'expanded muscle map shows neutral map with retry when unavailable and recovers on retry',
    (tester) async {
      final progressRepo = FakeProgressRepository(
        bodyMap: sampleActiveMap,
        failBodyMap: true,
      );
      await _pumpExpandedMap(
        tester,
        data: null,
        unavailable: true,
        progressRepository: progressRepo,
      );

      final neutralMap = tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(neutralMap.colorsBySlug, isEmpty);
      expect(find.byKey(const Key('muscle-map-retry')), findsOneWidget);

      progressRepo.failBodyMap = false;
      await tester.tap(find.byKey(const Key('muscle-map-retry')));
      await tester.pumpAndSettle();

      final loadedMap = tester.widget<MuscleMap>(find.byType(MuscleMap));
      expect(loadedMap.colorsBySlug, isNotEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  test('BodyMapVisual.muscleColor assigns 6 distinct non-red colors in dark and light themes', () {
    const groups = ['Back', 'Chest', 'Shoulders', 'Arms', 'Core', 'Legs'];
    for (final brightness in const [Brightness.dark, Brightness.light]) {
      final mapped = [
        for (final g in groups) BodyMapVisual.muscleColor(g, brightness),
      ];
      expect(mapped.toSet().length, 6);
      for (final color in mapped) {
        expect(color, isNot(BodyMapVisual.red));
      }
    }
  });

  testWidgets(
    'MuscleMapScreen opens zoomed Height and Weight detail screens with metric, imperial, and BMI info',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await _pumpExpandedMap(
        tester,
        data: sampleActiveMap,
        profileName: 'Efe',
        heightCm: 180,
        weightKg: 75,
      );

      // Tap small height badge -> HeightDetailScreen
      final heightBadge = find.byKey(const Key('muscle-map-height'));
      await tester.ensureVisible(heightBadge);
      await tester.pumpAndSettle();
      await tester.tap(heightBadge);
      await tester.pumpAndSettle();

      final heightScreen = find.byKey(const Key('height-detail-screen'));
      expect(heightScreen, findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('height-detail-value'))).data,
        '180 cm',
      );
      expect(
        find.descendant(of: heightScreen, matching: find.text('5 ft 11 in')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: heightScreen, matching: find.text('23.1')),
        findsOneWidget,
      );
      final heightBack = find.byKey(const Key('height-detail-back'));
      expect(tester.getSize(heightBack).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(heightBack).height, greaterThanOrEqualTo(48));
      await tester.tap(heightBack);
      await tester.pumpAndSettle();
      expect(heightScreen, findsNothing);

      // Tap small weight badge -> WeightDetailScreen
      final weightBadge = find.byKey(const Key('muscle-map-weight'));
      await tester.ensureVisible(weightBadge);
      await tester.pumpAndSettle();
      await tester.tap(weightBadge);
      await tester.pumpAndSettle();

      final weightScreen = find.byKey(const Key('weight-detail-screen'));
      expect(weightScreen, findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('weight-detail-value'))).data,
        '75 kg',
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('165 lb')),
        findsNothing,
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('NORMAL')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: weightScreen, matching: find.text('23.1')),
        findsOneWidget,
      );
      final weightBack = find.byKey(const Key('weight-detail-back'));
      expect(tester.getSize(weightBack).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(weightBack).height, greaterThanOrEqualTo(48));
      await tester.tap(weightBack);
      await tester.pumpAndSettle();
      expect(weightScreen, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleMapScreen Height and Weight detail screens handle imperial US locale, unset values, and 320x568 dark/light',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      // US imperial with real measurements at 320x568 in dark and light modes.
      for (final brightness in const [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpExpandedMap(
          tester,
          brightness: brightness,
          size: const Size(320, 568),
          data: sampleActiveMap,
          profileName: 'Alex',
          heightCm: 180,
          weightKg: 78,
        );

        await tester.ensureVisible(find.byKey(const Key('muscle-map-height')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('muscle-map-height')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('height-detail-value')))
              .data,
          '5 ft 11 in',
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('height-detail-back')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('muscle-map-weight')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('muscle-map-weight')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('weight-detail-value')))
              .data,
          '172 lb',
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('weight-detail-back')));
        await tester.pumpAndSettle();
      }

      // Unset (null) measurements render clean guidance without crashing.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpExpandedMap(
        tester,
        data: sampleActiveMap,
        heightCm: null,
        weightKg: null,
      );
      await tester.ensureVisible(find.byKey(const Key('muscle-map-height')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('muscle-map-height')));
      await tester.pumpAndSettle();
      expect(
        find.text('Add your height in Profile to see your scale marker.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('height-detail-back')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('muscle-map-weight')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('muscle-map-weight')));
      await tester.pumpAndSettle();
      expect(
        find.text('Add your weight in Profile to see your scale marker.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('weight-detail-back')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleFocusDetailScreen displays enlarged RadarChart and percentage legend first, then 6 colorful ordered rows below',
    (tester) async {
      await pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: sampleActiveMap,
        summary: sampleHomeSummary,
      );

      final card = find.byKey(const Key('muscle-focus-card'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      final detailScreen = find.byKey(const Key('muscle-focus-detail-screen'));
      expect(detailScreen, findsOneWidget);

      // 1. Radar card appears FIRST, with enlarged RadarChart + non-zero visual floor.
      final radarCardFinder = find.byKey(
        const Key('muscle-focus-detail-radar-card'),
      );
      final radarFinder = find.byKey(const Key('muscle-focus-detail-radar'));
      expect(radarCardFinder, findsOneWidget);
      expect(radarFinder, findsOneWidget);
      final radarWidget = tester.widget<RadarChart>(radarFinder);
      expect(radarWidget.pointColors, hasLength(6));
      expect(radarWidget.pointColors!.toSet().length, 6);
      expect(radarWidget.minVisualFraction, greaterThan(0));
      expect(radarWidget.size, greaterThanOrEqualTo(220));

      // 2. All 6 percentage legend items render below the radar chart inside the radar card.
      const radarOrder = [
        'chest',
        'back',
        'shoulders & neck',
        'arms',
        'core',
        'lower body',
      ];
      final radarRect = tester.getRect(radarFinder);
      for (final slug in radarOrder) {
        final legendFinder = find.byKey(Key('muscle-focus-radar-legend-$slug'));
        expect(legendFinder, findsOneWidget);
        expect(
          tester.getRect(legendFinder).top,
          greaterThanOrEqualTo(radarRect.bottom),
        );
      }

      final rowsCardFinder = find.byKey(
        const Key('muscle-focus-detail-rows-card'),
      );
      expect(rowsCardFinder, findsNothing);
      expect(find.text('Weekly Sets Breakdown'), findsNothing);
      await tester.tap(find.text('Detailed'));
      await tester.pumpAndSettle();

      // Individual target rows appear only in Detailed mode.
      expect(rowsCardFinder, findsOneWidget);
      expect(
        tester.getRect(rowsCardFinder).top,
        greaterThan(tester.getRect(radarCardFinder).bottom),
      );

      final rowRects = <Rect>[];
      const rowOrder = ['back', 'chest', 'shoulders', 'arms', 'core', 'legs'];
      for (final slug in rowOrder) {
        final rowFinder = find.byKey(Key('muscle-focus-detail-row-$slug'));
        expect(rowFinder, findsOneWidget);
        rowRects.add(tester.getRect(rowFinder));
      }
      for (var i = 1; i < rowRects.length; i++) {
        expect(rowRects[i].top, greaterThanOrEqualTo(rowRects[i - 1].bottom));
      }

      await tester.ensureVisible(find.text('Simple'));
      await tester.tap(find.text('Simple'));
      await tester.pumpAndSettle();
      expect(rowsCardFinder, findsNothing);

      final backButton = find.byKey(const Key('muscle-focus-detail-back'));
      expect(tester.getSize(backButton).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(backButton).height, greaterThanOrEqualTo(48));
      await tester.tap(backButton);
      await tester.pumpAndSettle();
      expect(detailScreen, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MuscleFocusDetailScreen handles single-muscle workout with target-scaled percentages, smooth curve, last-week ghost outline, and interactive tap-to-highlight callout',
    (tester) async {
      const singleMuscleMap = BodyMapData(
        hasWorkoutHistory: true,
        groups: [
          BodyMapGroup('Back', 0, 'rest'),
          BodyMapGroup('Chest', 6, 'building'),
          BodyMapGroup('Shoulders', 0, 'rest'),
          BodyMapGroup('Arms', 0, 'rest'),
          BodyMapGroup('Core', 0, 'rest'),
          BodyMapGroup('Legs', 0, 'rest'),
        ],
        previousWeekGroups: [
          BodyMapGroup('Back', 6, 'building'),
          BodyMapGroup('Chest', 8, 'building'),
          BodyMapGroup('Shoulders', 4, 'low'),
          BodyMapGroup('Arms', 6, 'building'),
          BodyMapGroup('Core', 4, 'low'),
          BodyMapGroup('Legs', 8, 'building'),
        ],
      );

      await pumpHome(
        tester,
        now: DateTime(2026, 12, 6, 12, 0),
        bodyMap: singleMuscleMap,
        summary: sampleHomeSummary,
      );

      final card = find.byKey(const Key('muscle-focus-card'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .data,
        hasLength(6),
      );
      await tester.tap(find.text('Detailed').first);
      await tester.pumpAndSettle();

      final chestLegend = find.byKey(
        const Key('muscle-focus-radar-legend-chest'),
      );
      expect(
        find.descendant(of: chestLegend, matching: find.text('50%')),
        findsOneWidget,
      );
      final backLegend = find.byKey(
        const Key('muscle-focus-radar-legend-back'),
      );
      expect(
        find.descendant(of: backLegend, matching: find.text('0%')),
        findsOneWidget,
      );
      final radar = tester.widget<RadarChart>(
        find.byKey(const Key('muscle-focus-detail-radar')),
      );
      expect(radar.minVisualFraction, greaterThan(0));
      expect(radar.smoothCurve, isTrue);
      expect(radar.ghostValues, hasLength(6));
      expect(radar.data.singleWhere((v) => v.label == 'CHEST').value, 50);
      expect(
        find.byKey(const Key('muscle-focus-ghost-legend')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('muscle-focus-selection-callout')),
        findsNothing,
      );

      // Tap Chest row -> highlights Chest spoke and shows callout + tip + last-week sets.
      final chestRow = find.byKey(const Key('muscle-focus-detail-row-chest'));
      await tester.ensureVisible(chestRow);
      await tester.pumpAndSettle();
      await tester.tap(chestRow);
      await tester.pumpAndSettle();

      final callout = find.byKey(const Key('muscle-focus-selection-callout'));
      expect(callout, findsOneWidget);
      expect(
        find.descendant(
          of: callout,
          matching: find.text('Chest · 6 / 12 sets · Building'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: callout,
          matching: find.text('6 more sets to reach Strong.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: callout, matching: find.text('Last week: 8 sets')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .selectedIndex,
        1,
      );

      // Tap Back legend item -> switches highlight to Back (index 0).
      await tester.ensureVisible(backLegend);
      await tester.pumpAndSettle();
      await tester.tap(backLegend);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RadarChart>(
              find.byKey(const Key('muscle-focus-detail-radar')),
            )
            .selectedIndex,
        0,
      );

      // Tapping Back again toggles selection off.
      await tester.tap(backLegend);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('muscle-focus-selection-callout')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home radar switches between six regions and all 15 targets', (
    tester,
  ) async {
    final groups = [
      for (final entry in exerciseTargetLabels.entries)
        BodyMapGroup(
          entry.value,
          entry.key == 'trapezius'
              ? 2
              : entry.key == 'back-wing'
              ? 3
              : 0,
          'low',
          targetId: entry.key,
        ),
    ];
    final previous = [
      for (final entry in exerciseTargetLabels.entries)
        BodyMapGroup(
          entry.value,
          entry.key == 'back-wing' ? 4 : 0,
          'low',
          targetId: entry.key,
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        home: MuscleFocusDetailScreen(
          data: BodyMapData(
            hasWorkoutHistory: true,
            groups: groups,
            previousWeekGroups: previous,
          ),
          unavailable: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    RadarChart radar() => tester.widget<RadarChart>(
      find.byKey(const Key('muscle-focus-detail-radar')),
    );
    expect(radar().data, hasLength(6));
    expect(radar().data.singleWhere((item) => item.label == 'BACK').sets, 5);
    expect(radar().ghostValues, hasLength(6));
    expect(
      find.byKey(const Key('muscle-focus-radar-legend-cardio')),
      findsNothing,
    );

    final detailed = find.byKey(const Key('muscle-radar-mode-detailed'));
    await tester.ensureVisible(detailed);
    await tester.pumpAndSettle();
    await tester.tap(detailed);
    await tester.pumpAndSettle();
    expect(radar().data, hasLength(15));
    expect(
      find.byKey(const Key('muscle-focus-radar-legend-cardio')),
      findsOneWidget,
    );
    expect(
      radar().data.singleWhere((item) => item.label == 'BACK / WING').value,
      25,
    );
  });
}

Future<void> _pumpExpandedMap(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  BodyMapData? data,
  bool unavailable = false,
  ProgressRepository? progressRepository,
  BodyGender bodyGender = BodyGender.male,
  String? profileName,
  num? heightCm,
  num? weightKg,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildGymTheme(Brightness.light),
        darkTheme: buildGymTheme(Brightness.dark),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: MuscleMapScreen(
          data: data,
          loadBodyMap: progressRepository?.currentWeekBodyMap,
          unavailable: unavailable,
          initialGender: bodyGender,
          profileName: profileName,
          heightCm: heightCm,
          weightKg: weightKg,
          onBack: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
