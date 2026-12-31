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
  group('PR 3.1 Exact Transformation Studio', () {
    testWidgets(
      'renders 4-pose pills without redundant heading, mini GimoMascotView, and dashed empty upload cards',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(_studioFrame(_InMemoryPhotoRepository()));
        await tester.pumpAndSettle();

        expect(find.text('TRANSFORMATION'), findsNothing);
        for (final poseKey in ['Front', 'Back', 'Left Side', 'Front Flexed']) {
          expect(
            find.byKey(ValueKey('transformation-pose-$poseKey')),
            findsOneWidget,
          );
        }
        expect(find.byType(GimoMascotView), findsOneWidget);
        expect(find.text('Add front photo'), findsNWidgets(2));
        expect(find.text('Tap to upload instantly'), findsNWidgets(2));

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
      'tapping photo card opens 2-column Quick Check-In with Before/After toggle, Upload/Clear, steppers, and Done CTA',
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
        expect(find.text('Before Check-In'), findsOneWidget);
        expect(find.text('Upload / Replace Photo'), findsOneWidget);
        expect(find.text('Clear'), findsOneWidget);
        expect(find.text('Done · See Differences'), findsOneWidget);

        // Stepper increments weight on slot 0 (seeds 75.0 kg when empty)
        final plusWeight = find.byKey(
          const ValueKey('checkin-step-plus-weight'),
        );
        await tester.ensureVisible(plusWeight);
        await tester.tap(plusWeight);
        await tester.pumpAndSettle();
        expect(repo.store[(pose: 'Front', index: 0)]?.weight, 75.0);

        // Switch inline to After slot and step BF%
        await tester.tap(find.byKey(const Key('checkin-slot-after')));
        await tester.pumpAndSettle();
        expect(find.text('After Check-In'), findsOneWidget);
        final plusFat = find.byKey(const ValueKey('checkin-step-plus-fat'));
        await tester.ensureVisible(plusFat);
        await tester.tap(plusFat);
        await tester.pumpAndSettle();
        expect(repo.store[(pose: 'Front', index: 1)]?.fat, 16.0);

        // Done · See Differences closes editor
        final done = find.byKey(const Key('checkin-done-cta'));
        await tester.ensureVisible(done);
        await tester.tap(done);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-quick-checkin')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'places 3-box Delta Scorecard above toolbar, swaps order, cycles lighting/align/curtain (15%-85%), and opens dark Share Poster modal',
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

        // Scorecard sits ABOVE the 4-action bottom toolbar
        final scorecardBottom = tester
            .getBottomLeft(
              find.byKey(const Key('transformation-delta-scorecard')),
            )
            .dy;
        final toolbarTop = tester
            .getTopLeft(find.byKey(const Key('transformation-tool-share')))
            .dy;
        expect(scorecardBottom, lessThan(toolbarTop));

        // 3-Box Delta Scorecard exact metrics
        expect(find.text('42 DAYS'), findsOneWidget);
        expect(find.text('BODY FAT'), findsOneWidget);
        expect(find.text('WEIGHT'), findsOneWidget);
        expect(find.text('FAT LOST'), findsOneWidget);
        expect(find.text('-5%'), findsOneWidget);
        expect(find.text('-4 kg'), findsOneWidget);
        expect(find.text('4.7 kg'), findsOneWidget);

        // Swap Before/After order via center <-> button
        expect(
          tester.getTopLeft(find.text('BEFORE')).dx,
          lessThan(tester.getTopLeft(find.text('AFTER')).dx),
        );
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

        // Cycle Lighting: Natural -> Bright -> Studio+
        expect(find.text('Natural'), findsOneWidget);
        await tester.tap(find.byKey(const Key('transformation-tool-lighting')));
        await tester.pumpAndSettle();
        expect(find.text('Bright'), findsOneWidget);
        await tester.tap(find.byKey(const Key('transformation-tool-lighting')));
        await tester.pumpAndSettle();
        expect(find.text('Studio+'), findsOneWidget);

        // Toggle Reveal -> Curtain stage + 15%..85% stops + Sweep
        await tester.tap(find.byKey(const Key('transformation-tool-reveal')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-curtain-stage')),
          findsOneWidget,
        );
        for (final stop in [15, 35, 50, 65, 85]) {
          expect(find.byKey(ValueKey('curtain-stop-$stop')), findsOneWidget);
        }
        expect(
          find.byKey(const Key('transformation-curtain-sweep')),
          findsOneWidget,
        );

        // Open dark Share Poster modal
        await tester.tap(find.byKey(const Key('transformation-tool-share')));
        await tester.pumpAndSettle();
        expect(find.text('GymVia Transformation'), findsOneWidget);
        expect(find.text('Consistency beats everything.'), findsOneWidget);
        expect(find.text('Save Collage Card'), findsOneWidget);
        expect(find.text('Close'), findsOneWidget);
      },
    );

    testWidgets('renders cleanly at 200% text scaling with zero overflow', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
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
