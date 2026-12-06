import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/dashboard/presentation/home_tab.dart';
import 'package:gymtracker/features/history/progress_repository.dart';

void main() {
  testWidgets('home uses account context and labels sample cards', (tester) async {
    await _pumpHome(tester);

    expect(find.text('GYMTRACKER'), findsOneWidget);
    expect(find.text('AHMET'), findsOneWidget);
    expect(find.text('Ready for your planned workout?'), findsOneWidget);
    expect(find.textContaining('DAY 3 ·'), findsOneWidget);
    expect(find.byType(MuscleMap), findsOneWidget);
    expect(find.byKey(const Key('morph-toggle')), findsNothing);
    expect(find.text('SAMPLE PREVIEW'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sample preview · day streak'),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Sample preview · day streak'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map entry points retain navigation callbacks', (tester) async {
    var opens = 0;
    await _pumpHome(tester, onOpenMuscleMap: () => opens++);
    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pump();
    expect(opens, 1);

    final card = find.byKey(const Key('muscle-focus-card'));
    await tester.scrollUntilVisible(card, 180, scrollable: find.byType(Scrollable));
    await tester.tap(card);
    await tester.pump();
    expect(opens, 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('home has no overflow at 320x568 in ${brightness.name} mode', (tester) async {
      await _pumpHome(
        tester,
        brightness: brightness,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byKey(const Key('home-screen')), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _pumpHome(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  VoidCallback? onOpenMuscleMap,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: buildGymTheme(Brightness.light),
    darkTheme: buildGymTheme(Brightness.dark),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    home: Scaffold(
      body: HomeTab(
        completedWorkoutIndexes: const {0, 1},
        onToggleWorkout: (_) {},
        onOpenMuscleMap: onOpenMuscleMap ?? () {},
        displayName: 'Ahmet',
        motivation: 'Ready for your planned workout?',
        streak: 3,
        bodyMapUnavailable: false,
        bodyMap: const BodyMapData(hasWorkoutHistory: true, groups: [
          BodyMapGroup('Back', 0, 'rest'),
          BodyMapGroup('Chest', 4, 'low'),
          BodyMapGroup('Shoulders', 8, 'building'),
          BodyMapGroup('Arms', 12, 'strong'),
          BodyMapGroup('Core', 0, 'rest'),
          BodyMapGroup('Legs', 0, 'rest'),
        ]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}
