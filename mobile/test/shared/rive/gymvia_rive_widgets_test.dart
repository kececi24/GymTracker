import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_palette_provider.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';

Widget _wrap(Widget child, {ProviderContainer? container}) {
  final inner = MaterialApp(
    theme: buildGymTheme(Brightness.light),
    home: Scaffold(body: Center(child: child)),
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: inner);
  }
  return ProviderScope(child: inner);
}

void main() {
  group('GymVia Rive Bridge (test-safe fallback mode)', () {
    test('detects widget test environment safely', () {
      expect(GymViaRiveRuntime.isTestEnvironment, isTrue);
    });

    testWidgets('GimoMascotView renders and handles tap callback', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        _wrap(
          GimoMascotView(
            pose: GimoPose.trophy,
            onTap: () => tapped++,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(GimoMascotView), findsOneWidget);
      await tester.tap(find.byType(GimoMascotView));
      expect(tapped, 1);
    });

    testWidgets('GimoSideRunView renders cleanly', (tester) async {
      await tester.pumpWidget(
        _wrap(const GimoSideRunView(pose: GimoSideRunPose.sprint)),
      );
      await tester.pump();

      expect(find.byType(GimoSideRunView), findsOneWidget);
    });

    testWidgets('RiveSetCheckButton toggles completion state', (tester) async {
      var done = false;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => RiveSetCheckButton(
              completed: done,
              onChanged: (next) => setState(() => done = next),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(RiveSetCheckButton));
      await tester.pump();
      expect(done, isTrue);

      await tester.tap(find.byType(RiveSetCheckButton));
      await tester.pump();
      expect(done, isFalse);
    });

    testWidgets('RiveThemeOrbButton cycles gymPaletteProvider across 4 themes', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      GymViaPalette? lastSeen;
      await tester.pumpWidget(
        _wrap(
          RiveThemeOrbButton(onPaletteChanged: (p) => lastSeen = p),
          container: container,
        ),
      );
      await tester.pump();

      expect(container.read(gymPaletteProvider), GymViaPalette.electricMint);
      await tester.tap(find.byType(RiveThemeOrbButton));
      await tester.pump();
      expect(container.read(gymPaletteProvider), GymViaPalette.coralFlame);
      expect(lastSeen, GymViaPalette.coralFlame);

      await tester.tap(find.byType(RiveThemeOrbButton));
      await tester.pump();
      expect(
        container.read(gymPaletteProvider),
        GymViaPalette.championshipGold,
      );
    });

    testWidgets('RiveRestTimerCard, FocusMusclesBody, and Overlays render', (
      tester,
    ) async {
      var dismissed = false;
      await tester.pumpWidget(
        _wrap(
          Stack(
            children: [
              const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RiveRestTimerCard(
                    state: RiveRestTimerState.active,
                    getReady: true,
                  ),
                  SizedBox(height: 12),
                  RiveFocusMusclesBody(chest: true, arms: true),
                ],
              ),
              RiveCelebrationOverlay(
                visible: true,
                onDismiss: () => dismissed = true,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.text('GET READY!'), findsOneWidget);
      expect(find.text('Workout Complete!'), findsOneWidget);
      await tester.tap(find.text('Workout Complete!'));
      expect(dismissed, isTrue);
    });
  });
}
