import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/progress/data/transformation_photo_repository.dart';
import 'package:gymtracker/features/progress/domain/transformation_photo.dart';
import 'package:gymtracker/features/progress/presentation/transformation/transformation_view.dart';
import 'package:gymtracker/shared/rive/gimo_mascot_view.dart';

import '../../support/fake_transformation_photo_repository.dart';

Uint8List _pixel() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNoaGgAAAMEAYFL09IQAAAAAElFTkSuQmCC',
);

class _DeferredPhotoRepository extends FakeTransformationPhotoRepository {
  Completer<Map<TransformationPhotoSlot, TransformationPhoto>> next =
      Completer();

  @override
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load() =>
      next.future;
}

Widget _studioFrame(
  TransformationPhotoRepository repository, {
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  Widget studio = const TransformationView(),
}) => ProviderScope(
  overrides: [
    transformationPhotoRepositoryProvider.overrideWithValue(repository),
  ],
  child: MaterialApp(
    theme: buildGymTheme(brightness, palette: GymViaPalette.electricMint),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: studio,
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

        await tester.pumpWidget(
          _studioFrame(FakeTransformationPhotoRepository()),
        );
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

        final repo = FakeTransformationPhotoRepository();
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

        final repo = FakeTransformationPhotoRepository({
          (pose: 'Front', index: 0): TransformationPhoto(
            date: DateTime(2026, 9, 1, 23, 59),
            weight: 82.0,
            fat: 20.0,
            score: 72,
            isSaved: true,
          ),
          (pose: 'Front', index: 1): TransformationPhoto(
            date: DateTime(2026, 10, 13, 0, 1),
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
        expect(find.text('-5 pp'), findsOneWidget);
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

        // Reveal's tag works as a screen-reader action as well as a touch target.

        tester.semantics.tap(find.semantics.byLabel('Edit after photo'));
        await tester.pumpAndSettle();
        expect(find.text('After Check-In'), findsOneWidget);
        await tester.tap(find.byKey(const Key('checkin-done-cta')));
        await tester.pumpAndSettle();

        // Open dark Share Poster modal
        await tester.tap(find.byKey(const Key('transformation-tool-share')));
        await tester.pumpAndSettle();
        expect(find.text('GymVia Transformation'), findsOneWidget);
        expect(find.text('Consistency beats everything.'), findsOneWidget);
        expect(find.text('Save Collage Card'), findsOneWidget);
        expect(find.text('Close'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('-5 pp'),
          ),
          findsOneWidget,
        );
        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.tap(find.text('Copy text summary'));
        await tester.pumpAndSettle();
        expect(copied, contains('over 42 days'));
        expect(copied, contains('-5 percentage points in body fat'));
      },
    );

    testWidgets(
      'Done validates and atomically saves typed fields without IME submission; slot switching saves the previous slot',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(420, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = FakeTransformationPhotoRepository();
        await tester.pumpWidget(_studioFrame(repo));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
        );
        await tester.pumpAndSettle();

        final weight = find.byKey(const ValueKey('Front-0-weight'));
        final fat = find.byKey(const ValueKey('Front-0-fat'));
        final score = find.byKey(const ValueKey('Front-0-score'));
        final done = find.byKey(const Key('checkin-done-cta'));
        await tester.enterText(weight, '80.5');
        await tester.enterText(fat, '18.5');
        await tester.enterText(score, '101');
        await tester.ensureVisible(done);
        await tester.tap(done);
        await tester.pumpAndSettle();
        expect(find.text('Before Check-In'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('transformation-quick-checkin')),
            matching: find.text('Enter a value between 0 and 100.'),
          ),
          findsOneWidget,
        );
        expect(repo.writes, isEmpty);

        await tester.enterText(score, '82');
        final afterButton = find.byKey(const Key('checkin-slot-after'));
        await tester.ensureVisible(afterButton);
        await tester.tap(afterButton);
        await tester.pumpAndSettle();
        expect(find.text('After Check-In'), findsOneWidget);
        expect(repo.writes, hasLength(1));
        final before = repo.store[(pose: 'Front', index: 0)]!;
        expect((before.weight, before.fat, before.score), (80.5, 18.5, 82));

        await tester.enterText(
          find.byKey(const ValueKey('Front-1-weight')),
          '77.2',
        );
        await tester.enterText(
          find.byKey(const ValueKey('Front-1-score')),
          '90',
        );
        await tester.ensureVisible(done);
        await tester.tap(done);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('transformation-quick-checkin')),
          findsNothing,
        );
        expect(repo.writes, hasLength(2));
        final after = repo.store[(pose: 'Front', index: 1)]!;
        expect((after.weight, after.fat, after.score), (77.2, 0.0, 90));
      },
    );

    testWidgets(
      'a pending or failed load cannot replace a saved photo; retry restores the full record before editing',
      (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        tester.view.physicalSize = const Size(420, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = _DeferredPhotoRepository();
        final bytes = _pixel();
        const slot = (pose: 'Front', index: 0);
        await tester.pumpWidget(_studioFrame(repo));
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
          findsNothing,
        );
        repo.next.completeError(StateError('offline'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
          findsNothing,
        );
        expect(repo.writes, isEmpty);
        repo.next = Completer();
        await tester.tap(find.text('Retry loading photos'));
        await tester.pump();
        repo.next.complete({
          slot: TransformationPhoto(
            date: DateTime(2026, 10, 1),
            weight: 84,
            fat: 20,
            score: 68,
            imageBytes: bytes,
            isSaved: true,
          ),
        });
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
        );
        await tester.pumpAndSettle();
        final weight = find.byKey(const ValueKey('Front-0-weight'));
        expect(tester.widget<TextFormField>(weight).controller!.text, '84');
        await tester.enterText(weight, '86');
        final step = find.byKey(const ValueKey('checkin-step-plus-weight'));
        await tester.ensureVisible(step);
        await tester.tap(step);
        await tester.pumpAndSettle();
        final edited = repo.store[slot]!;
        expect((edited.weight, edited.fat, edited.score), (86.5, 20.0, 68));
        expect(edited.imageBytes, same(bytes));
        expect(repo.writes, hasLength(1));
      },
    );

    testWidgets(
      'private check-in, nested pickers and share poster leave the root navigator when their owner is removed',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final visible = ValueNotifier(true);
        addTearDown(visible.dispose);
        final repo = FakeTransformationPhotoRepository();
        await tester.pumpWidget(
          _studioFrame(
            repo,
            studio: ValueListenableBuilder<bool>(
              valueListenable: visible,
              builder: (context, show, _) =>
                  show ? const TransformationView() : const Text('Signed out'),
            ),
          ),
        );
        for (final mode in ['poster', 'calendar', 'source']) {
          visible.value = true;
          await tester.pumpAndSettle();
          if (mode == 'poster') {
            await tester.tap(
              find.byKey(const Key('transformation-tool-share')),
            );
            await tester.pumpAndSettle();
            expect(find.text('GymVia Transformation'), findsOneWidget);
          } else {
            await tester.tap(
              find.byKey(const ValueKey('transformation-photo-slot-0')),
            );
            await tester.pumpAndSettle();
            final nested = mode == 'calendar'
                ? find.byKey(const Key('checkin-date-picker'))
                : find.byKey(const Key('checkin-pick-gallery'));
            await tester.tap(nested);
            await tester.pumpAndSettle();
            expect(
              mode == 'calendar'
                  ? find.byType(DatePickerDialog)
                  : find.text('Choose from Gallery'),
              findsOneWidget,
            );
          }
          visible.value = false;
          await tester.pumpAndSettle();
          expect(find.text('Signed out'), findsOneWidget);
          expect(find.text('GymVia Transformation'), findsNothing);
          expect(
            find.byKey(const Key('transformation-quick-checkin')),
            findsNothing,
          );
          expect(find.text('Choose from Gallery'), findsNothing);
          expect(find.byType(DatePickerDialog), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'week shortcuts stay inside the date-picker range and clearing a photo keeps its date',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const slot = (pose: 'Front', index: 0);
        final date = DateTime(1900);
        final repo = FakeTransformationPhotoRepository({
          slot: TransformationPhoto(
            date: date,
            weight: 0,
            fat: 0,
            score: 0,
            imageBytes: _pixel(),
            isSaved: true,
          ),
        });
        await tester.pumpWidget(_studioFrame(repo));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('transformation-photo-slot-0')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('checkin-date-minus-7d')));
        await tester.pumpAndSettle();
        expect(repo.writes, isEmpty);
        await tester.tap(find.byKey(const Key('checkin-date-picker')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DatePickerDialog>(find.byType(DatePickerDialog))
              .initialDate,
          date,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('checkin-clear-photo')));
        await tester.pumpAndSettle();
        final cleared = repo.store[slot]!;
        expect(cleared.imageBytes, isNull);
        expect(cleared.isSaved, isTrue);
        expect(cleared.date, date);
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

      final repo = FakeTransformationPhotoRepository({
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
