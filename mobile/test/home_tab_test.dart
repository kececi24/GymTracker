import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/dashboard/domain/home_models.dart';
import 'package:gymtracker/features/dashboard/presentation/home_tab.dart';

void main() {
  test('body measurements map to the reference non-uniform scale', () {
    const measurements = BodyMeasurements(biceps: 38, height: 180, chest: 104);

    expect(measurements.modelScale.x, closeTo((38 / 35) * (104 / 100), 0.0001));
    expect(measurements.modelScale.y, closeTo(180 / 175, 0.0001));
    expect(measurements.modelScale.z, closeTo(104 / 100, 0.0001));
  });

  testWidgets('renders the Home reference content and valid Unicode', (
    tester,
  ) async {
    await _pumpHome(tester);

    expect(find.text('GYMTRACKER'), findsOneWidget);
    expect(find.text('Day 14 · Fri Aug 22'), findsOneWidget);
    expect(find.text("78% through today's program."), findsOneWidget);
    expect(find.text('♥ 94'), findsOneWidget);
    expect(find.text('78%'), findsWidgets);
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('90%'), findsWidgets);
    expect(find.text('55%'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('4 sets · 8 reps · Chest'), findsOneWidget);
    expect(find.text('2/4 done'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Day streak — crushing it!'),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Day streak — crushing it!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Morph controls open and update the body measurements', (
    tester,
  ) async {
    await _pumpHome(tester);

    expect(find.text('3D MODEL PARAMETRIC MORPH'), findsNothing);
    await tester.tap(find.byKey(const Key('morph-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('3D MODEL PARAMETRIC MORPH'), findsOneWidget);
    expect(find.text('38 cm'), findsOneWidget);
    expect(find.text('104 cm'), findsOneWidget);
    expect(find.text('180 cm'), findsOneWidget);

    final bicepsSlider = tester.widget<Slider>(
      find.byKey(const Key('morph-biceps-(arms)')),
    );
    expect(bicepsSlider.min, 28);
    expect(bicepsSlider.max, 48);
    bicepsSlider.onChanged!(48);
    await tester.pump();

    expect(find.text('48 cm'), findsOneWidget);
    final home = tester.widget<HomeTab>(find.byType(HomeTab));
    expect(home.measurements.biceps, 48);
  });

  testWidgets('workout completion updates immediately', (tester) async {
    await _pumpHome(tester);

    final bench = find.byKey(const Key('home-workout-0'));
    await tester.scrollUntilVisible(
      bench,
      250,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(bench);
    await tester.pumpAndSettle();

    expect(find.text('1/4 done'), findsOneWidget);
  });

  testWidgets('both muscle map entry points invoke the callback', (
    tester,
  ) async {
    var opens = 0;
    await _pumpHome(tester, onOpenMuscleMap: () => opens++);

    await tester.tap(find.byKey(const Key('muscle-map-preview')));
    await tester.pump();
    expect(opens, 1);

    final focusCard = find.byKey(const Key('muscle-focus-card'));
    await tester.scrollUntilVisible(
      focusCard,
      180,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(focusCard);
    await tester.pump();
    expect(opens, 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Home has no overflow at 320x568 in ${brightness.name} mode', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        brightness: brightness,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byKey(const Key('home-screen')),
        const Offset(0, -500),
      );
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
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGymTheme(Brightness.light),
      darkTheme: buildGymTheme(Brightness.dark),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Scaffold(
        body: _HomeHarness(onOpenMuscleMap: onOpenMuscleMap ?? () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _HomeHarness extends StatefulWidget {
  const _HomeHarness({required this.onOpenMuscleMap});

  final VoidCallback onOpenMuscleMap;

  @override
  State<_HomeHarness> createState() => _HomeHarnessState();
}

class _HomeHarnessState extends State<_HomeHarness> {
  Set<int> completed = {0, 1};
  BodyMeasurements measurements = const BodyMeasurements();
  bool showMorphControls = false;

  @override
  Widget build(BuildContext context) {
    return HomeTab(
      completedWorkoutIndexes: completed,
      measurements: measurements,
      showMorphControls: showMorphControls,
      onToggleWorkout: (index) {
        setState(() {
          completed = {...completed};
          completed.contains(index)
              ? completed.remove(index)
              : completed.add(index);
        });
      },
      onMeasurementsChanged: (value) => setState(() => measurements = value),
      onMorphControlsChanged: (value) =>
          setState(() => showMorphControls = value),
      onOpenMuscleMap: widget.onOpenMuscleMap,
      anatomyBuilder: (context, value) => ColoredBox(
        color: Colors.transparent,
        child: Center(
          child: Text(
            '3D ${value.biceps.round()}/${value.chest.round()}/${value.height.round()}',
          ),
        ),
      ),
    );
  }
}
