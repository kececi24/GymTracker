// From mobile/ on a Linux host:
// dart run rive_native:setup --platform linux
// flutter test tool/rive/native_bundle_test.dart
// This is separate from the widget suite, which exercises the Flutter fallback.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/shared/rive/gymvia_rive.dart';
import 'package:rive/rive.dart' as rive;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the shipped binary loads and exposes the bindings used by the widgets',
    () async {
      final init = await rive.RiveNative.init();
      expect(
        init,
        isNot(isA<rive.RiveNativeInitFailed>()),
        reason: 'Native runtime unavailable: $init',
      );
      final bundle = await loadGymViaRiveBundle(rive.Factory.flutter);
      expect(bundle, isNotNull);
      addTearDown(bundle!.dispose);
      final theme = bundle.themeInstance!;
      for (final palette in GymViaPalette.values) {
        bundle.applyPalette(palette);
        expect(theme.color('accentMint')!.value, palette.primary);
      }

      for (final (artboard, numbers, booleans, triggers) in [
        (
          GymViaArtboards.gimoMascot,
          ['gimoState'],
          <String>[],
          [
            'gimoFlexTrigger',
            'gimoBackflipTrigger',
            'gimoRunGoalTrigger',
            'gimoHeavyPRTrigger',
          ],
        ),
        (GymViaArtboards.gimoSideRun, ['sideRunState'], <String>[], <String>[]),
        (GymViaArtboards.setCheckButton, ['done'], <String>[], <String>[]),
        (
          GymViaArtboards.restTimerCard,
          ['restMode'],
          ['restGetReady'],
          ['restRestartTrigger', 'restExtendTrigger'],
        ),
        (
          GymViaArtboards.celebrationOverlay,
          <String>[],
          ['showCelebration'],
          <String>[],
        ),
        (
          GymViaArtboards.focusMusclesBody,
          ['focusChest', 'focusArms', 'focusAbs', 'focusBack', 'focusLegs'],
          <String>[],
          <String>[],
        ),
        (GymViaArtboards.themeOrbButton, ['onbGoal'], <String>[], <String>[]),
      ]) {
        final controller = bundle.createController(artboard);
        expect(controller, isNotNull, reason: artboard);
        try {
          final model = controller!.viewModelInstance!;
          for (final name in numbers) {
            expect(model.number(name), isNotNull, reason: '$artboard.$name');
          }
          for (final name in booleans) {
            expect(model.boolean(name), isNotNull, reason: '$artboard.$name');
          }
          for (final name in triggers) {
            expect(model.trigger(name), isNotNull, reason: '$artboard.$name');
          }
        } finally {
          controller?.dispose();
        }
      }
    },
  );
}
