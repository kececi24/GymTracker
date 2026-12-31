import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/progress/data/transformation_photo_repository.dart';
import 'package:gymtracker/features/progress/domain/transformation_photo.dart';
import 'package:gymtracker/features/progress/presentation/transformation/transformation_view.dart';
import 'package:gymtracker/shared/rive/gimo_mascot_view.dart';

class _InMemoryPhotoRepository implements TransformationPhotoRepository {
  _InMemoryPhotoRepository([
    Map<TransformationPhotoSlot, TransformationPhoto>? initial,
  ]) : store = Map.of(initial ?? const {});

  final Map<TransformationPhotoSlot, TransformationPhoto> store;
  final writes = <(TransformationPhotoSlot, TransformationPhoto)>[];

  @override
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load() async =>
      Map.of(store);

  @override
  Future<void> save(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    store[slot] = photo;
    writes.add((slot, photo));
  }
}

Widget _studioFrame(
  TransformationPhotoRepository repository, {
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) => ProviderScope(
  overrides: [
    transformationPhotoRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(
    theme: buildGymTheme(brightness, palette: GymViaPalette.electricMint),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: const Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: TransformationView(),
      ),
    ),
  ),
);

void main() {
  group('PR 3 Transformation Studio', () {
    testWidgets(
      'renders 4-pose pills, mini GimoMascotView, and empty upload prompts with zero fake data',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_studioFrame(_InMemoryPhotoRepository()));
        await tester.pumpAndSettle();

        for (final poseKey in ['Front', 'Back', 'Left Side', 'Front Flexed']) {
          expect(
            find.byKey(ValueKey('transformation-pose-$poseKey')),
            findsOneWidget,
          );
        }
        expect(find.byType(GimoMascotView), findsOneWidget);
        expect(find.text('Add front photo'), findsNWidgets(2));
        expect(find.text('Start your transformation'), findsOneWidget);

        // Switching to Side uses backend pose key 'Left Side'
        await tester.tap(
          find.byKey(const ValueKey('transformation-pose-Left Side')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Add left side photo'), findsNWidgets(2));

        // Switching to Flexed uses backend pose key 'Front Flexed'
        await tester.tap(
          find.byKey(const ValueKey('transformation-pose-Front Flexed')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Add front flexed photo'), findsNWidgets(2));
      },
    );

    testWidgets(
      'tapping photo card opens inline Quick Check-In with Before/After toggle, date presets, and steppers',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(393, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _InMemoryPhotoRepository();
        await tester.pumpWidget(_studioFrame(repo));
        await tester.pumpAndSettle();

        // Tap Before photo card directly
        await tester.tap(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-quick-checkin')),
          findsOneWidget,
        );

        // Stepper increments weight on slot 0 (seeds 75.0 kg when empty)
        final plusWeight = find.byKey(
          const ValueKey('checkin-step-plus-weight'),
        );
        await tester.ensureVisible(plusWeight);
        await tester.tap(plusWeight);
        await tester.pumpAndSettle();
        expect(repo.store[(pose: 'Front', index: 0)]?.weight, 75.0);

        // Switch inline to After slot and nudge date -7d + step BF%
        await tester.tap(find.byKey(const Key('checkin-slot-after')));
        await tester.pumpAndSettle();
        final plusFat = find.byKey(const ValueKey('checkin-step-plus-fat'));
        await tester.ensureVisible(plusFat);
        await tester.tap(plusFat);
        await tester.pumpAndSettle();
        expect(repo.store[(pose: 'Front', index: 1)]?.fat, 16.0);
      },
    );

    testWidgets(
      'computes live delta badges, swaps order, cycles lighting/align/reveal curtain, and opens Share Poster',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(393, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _InMemoryPhotoRepository({
          (pose: 'Front', index: 0): TransformationPhoto(
            date: DateTime(2026, 9, 1),
            weight: 82.0,
            fat: 20.0,
            score: 72,
            isSaved: true,
          ),
          (pose: 'Front', index: 1): TransformationPhoto(
            date: DateTime(2026, 10, 13),
            weight: 78.0,
            fat: 15.0,
            score: 86,
            isSaved: true,
          ),
        });
        await tester.pumpWidget(_studioFrame(repo));
        await tester.pumpAndSettle();

        // Live Delta Scorecard badges: 42 days, -4 kg, -5% BF, est fat lost, Score +14
        expect(find.text('42 days'), findsOneWidget);
        expect(find.text('-4 kg'), findsOneWidget);
        expect(find.text('-5% BF'), findsOneWidget);
        expect(find.text('-4.7 kg fat'), findsOneWidget);
        expect(find.text('Score +14'), findsOneWidget);

        // Swap Before/After order via center <-> button
        final beforeBeforeSwap = tester.getTopLeft(find.text('BEFORE')).dx;
        final afterBeforeSwap = tester.getTopLeft(find.text('AFTER')).dx;
        expect(beforeBeforeSwap, lessThan(afterBeforeSwap));

        await tester.tap(find.byKey(const Key('transformation-swap-order')));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('AFTER')).dx,
          lessThan(tester.getTopLeft(find.text('BEFORE')).dx),
        );

        // Toggle Align -> renders reticle
        await tester.tap(find.byKey(const Key('transformation-tool-align')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-align-reticle')),
          findsNWidgets(2),
        );

        // Cycle Lighting: Natural -> Bright -> Studio+ -> Natural
        expect(find.text('Natural'), findsOneWidget);
        await tester.tap(find.byKey(const Key('transformation-tool-lighting')));
        await tester.pumpAndSettle();
        expect(find.text('Bright'), findsOneWidget);
        await tester.tap(find.byKey(const Key('transformation-tool-lighting')));
        await tester.pumpAndSettle();
        expect(find.text('Studio+'), findsOneWidget);

        // Toggle Reveal -> Curtain stage + 5 stops + Sweep
        await tester.tap(find.byKey(const Key('transformation-tool-reveal')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-curtain-stage')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('curtain-stop-25')), findsOneWidget);
        expect(
          find.byKey(const Key('transformation-curtain-sweep')),
          findsOneWidget,
        );

        // Open Share Poster modal
        await tester.tap(find.byKey(const Key('transformation-tool-share')));
        await tester.pumpAndSettle();
        expect(find.text('Share Transformation'), findsOneWidget);
        expect(find.text('Save Poster PNG'), findsOneWidget);
        expect(find.text('Copy Summary'), findsOneWidget);
      },
    );

    testWidgets('renders cleanly at 200% text scaling with zero overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _InMemoryPhotoRepository({
        (pose: 'Front', index: 0): TransformationPhoto(
          date: DateTime(2026, 9, 1),
          weight: 82.0,
          fat: 20.0,
          score: 72,
          isSaved: true,
        ),
        (pose: 'Front', index: 1): TransformationPhoto(
          date: DateTime(2026, 10, 13),
          weight: 78.0,
          fat: 15.0,
          score: 86,
          isSaved: true,
        ),
      });

      await tester.pumpWidget(_studioFrame(repo, textScale: 2.0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
