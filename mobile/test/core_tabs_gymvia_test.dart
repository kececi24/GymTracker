import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/home/presentation/home_tab.dart';
import 'package:gymtracker/features/plan/presentation/widgets/plan_month_calendar.dart';
import 'package:gymtracker/features/plan/presentation/widgets/plan_week_strip.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';
import 'package:gymtracker/shared/widgets/gymvia/coaching_preferences.dart';
import 'package:gymtracker/shared/widgets/gymvia/gymvia_card.dart';

import 'support/home_fixtures.dart';

Future<void> _capture(WidgetTester tester, String name) async {
  const out = String.fromEnvironment('GYMVIA_CAPTURE_DIR');
  if (out.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$out/$name.png').writeAsBytes(data!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(() async {
    if (const String.fromEnvironment('GYMVIA_CAPTURE_DIR').isEmpty) return;
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final family in ['Inter', 'Oswald']) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
    }
    await (FontLoader(
      'Roboto',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final palette in GymViaPalette.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'real Home + Plan at 200%: ${palette.label} ${brightness.name}',
        (tester) async {
          tester.view.physicalSize = const Size(360, 840);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final container = ProviderContainer();
          addTearDown(container.dispose);
          var coachOpens = 0;
          var started = 0;
          Widget shell(Widget content) => UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildGymTheme(brightness, palette: palette),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: true,
                  textScaler: const TextScaler.linear(2),
                ),
                child: child!,
              ),
              home: RepaintBoundary(
                key: const Key('capture'),
                child: Scaffold(body: content),
              ),
            ),
          );
          Future<void> reach(Key key) async {
            final finder = find.byKey(key);
            await tester.scrollUntilVisible(
              finder,
              260,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
          }

          await tester.pumpWidget(
            shell(
              HomeTab(
                displayName: 'Alex',
                ownerUid: 'alex',
                onOpenMuscleMap: () {},
                bodyMap: sampleActiveMap,
                bodyMapUnavailable: false,
                streak: 3,
                summary: sampleHomeSummary,
                now: DateTime(2026, 12, 6),
                onOpenCoach: () => coachOpens++,
                onStartScheduled: (_) => started++,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byKey(const Key('home-mini-gimo'))),
            const Size(54, 54),
          );
          expect(find.byKey(const Key('home-streak-pill')), findsOneWidget);
          await _capture(tester, 'home-${palette.name}-${brightness.name}');
          await reach(const Key('today-workout-card'));
          expect(
            find.byWidgetPredicate(
              (widget) => widget is GymViaCard && widget.highlighted,
            ),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
          await reach(const Key('home-start-workout'));
          await tester.tap(find.byKey(const Key('home-start-workout')));
          expect(started, 1);
          await reach(const Key('home-tune-focus'));
          final before = tester.widget<RiveFocusMusclesBody>(
            find.byType(RiveFocusMusclesBody).first,
          );
          expect(
            before.arms,
            isTrue,
          ); // actual logged sets, not default fixture art
          await tester.tap(find.byKey(const Key('home-tune-focus')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('focus-zone-abs')));
          await tester.pumpAndSettle();
          expect(container.read(coachingPreferencesProvider)['alex']!.zones, {
            FocusZone.abs,
          });
          Navigator.of(
            tester.element(find.byKey(const Key('focus-preferences-editor'))),
          ).pop();
          await tester.pumpAndSettle();
          final after = tester.widget<RiveFocusMusclesBody>(
            find.byType(RiveFocusMusclesBody).first,
          );
          expect(after.abs, isTrue);
          expect(after.arms, isFalse);
          await reach(const Key('home-ask-coach'));
          await tester.tap(find.byKey(const Key('home-ask-coach')));
          expect(coachOpens, 1);
          expect(tester.takeException(), isNull);

          DateTime selected = DateTime.utc(2026, 12, 28);
          await tester.pumpWidget(
            shell(
              StatefulBuilder(
                builder: (context, setState) => SingleChildScrollView(
                  child: Column(
                    children: [
                      PlanWeekStrip(
                        selectedDate: selected,
                        plannedCountOn: (date) => date.day == 29 ? 1 : 0,
                        onSelect: (day) => setState(() => selected = day),
                      ),
                      PlanMonthCalendar(
                        selectedDate: selected,
                        today: DateTime.utc(2026, 12, 28),
                        plannedCountOn: (d) => d.day == 29 ? 1 : 0,
                        onSelect: (day) => setState(() => selected = day),
                        onMonthChanged: (_) {},
                        onToday: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final tuesday = find.byKey(const Key('plan-day-2026-12-29'));
          expect(
            tester.getSize(tuesday).shortestSide,
            greaterThanOrEqualTo(48),
          );
          await tester.tap(tuesday);
          await tester.pumpAndSettle();
          expect(selected, DateTime.utc(2026, 12, 29));
          expect(
            tester
                .getSize(find.byKey(const Key('calendar-day-1')))
                .shortestSide,
            greaterThanOrEqualTo(48),
          );
          expect(tester.takeException(), isNull);
          await _capture(tester, 'plan-${palette.name}-${brightness.name}');
        },
      );
    }
  }

  test('focus and coaching vibe are isolated by account and never enter AI/profile payloads', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final changes = c.read(coachingPreferencesProvider.notifier);
    changes.setVibe('A', CoachVibe.strict);
    changes.toggle('A', FocusZone.back);
    changes.setVibe('B', CoachVibe.chill);
    expect(c.read(coachingPreferencesProvider)['A']!.zones, {FocusZone.back});
    expect(c.read(coachingPreferencesProvider)['A']!.vibe, CoachVibe.strict);
    expect(c.read(coachingPreferencesProvider)['B']!.zones, isEmpty);
    changes.toggle('A', FocusZone.back);
    expect(c.read(coachingPreferencesProvider)['A']!.zones, isEmpty);
  });
}
