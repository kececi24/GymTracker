// Optional Linux integration: see README.md, "Testing the Rive asset".
// This intentionally exercises the shipped binary, not the widget-test fallback.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';
import 'package:rive/rive.dart' as rive;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'live timer, set check and completion card bind real artboards without displaying prototype values',
    (t) async {
      late GymViaRiveBundle bundle;
      await t.runAsync(() async {
        final status = await rive.RiveNative.init();
        expect(status, isNot(isA<rive.RiveNativeInitFailed>()));
        bundle = (await loadGymViaRiveBundle(rive.Factory.flutter))!;
      });
      final container = ProviderContainer(
        overrides: [gymViaRiveBundleProvider.overrideWith((_) async => bundle)],
      );
      try {
        var seconds = 90, checked = false, show = false;
        late StateSetter redraw;
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildGymTheme(
                Brightness.dark,
                palette: GymViaPalette.skyCyan,
              ),
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (ctx, setState) {
                    redraw = setState;
                    return Stack(
                      children: [
                        Column(
                          children: [
                            RiveRestTimerCard(
                              state: RiveRestTimerState.active,
                              getReady: seconds <= 5,
                              secondsRemaining: seconds,
                              totalSeconds: 90,
                            ),
                            RiveSetCheckButton(
                              completed: checked,
                              size: 48,
                              onChanged: (v) => redraw(() => checked = v),
                            ),
                          ],
                        ),
                        if (show)
                          RiveCelebrationOverlay(
                            visible: true,
                            summary: const Text('2/4 sets · 700 kg·reps'),
                            onDismiss: () => redraw(() => show = false),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        rive.ViewModelInstance model(Type parent) => t
            .widget<rive.RiveWidget>(
              find.descendant(
                of: find.byType(parent),
                matching: find.byType(rive.RiveWidget),
              ),
            )
            .controller
            .viewModelInstance!;
        expect(find.text('1:30'), findsOneWidget);
        expect(model(RiveRestTimerCard).number('restMode')!.value, 1);
        expect(find.byKey(const Key('native-checked-mark')), findsNothing);
        await t.tap(find.byType(RiveSetCheckButton));
        await t.pump();
        expect(model(RiveSetCheckButton).number('done')!.value, 1);
        expect(find.byKey(const Key('native-checked-mark')), findsOneWidget);
        redraw(() => seconds = 5);
        await t.pump();
        expect(find.text('GET READY!'), findsOneWidget);
        expect(find.text('0:05'), findsOneWidget);
        expect(model(RiveRestTimerCard).boolean('restGetReady')!.value, isTrue);
        redraw(() => show = true);
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        expect(
          model(RiveCelebrationOverlay).boolean('showCelebration')!.value,
          isTrue,
        );
        expect(find.text('2/4 sets · 700 kg·reps'), findsOneWidget);
        await t.tap(find.byKey(const Key('dismiss-workout-summary')));
        await t.pump();
        expect(find.byType(RiveCelebrationOverlay), findsNothing);
        expect(t.takeException(), isNull);
      } finally {
        await t.pumpWidget(const SizedBox.shrink());
        container.dispose();
        bundle.dispose();
      }
    },
  );
}
