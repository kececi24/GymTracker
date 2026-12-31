import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/progress/data/transformation_photo_repository.dart';
import 'package:gymtracker/features/progress/domain/transformation_photo.dart';
import 'package:gymtracker/features/progress/presentation/transformation/transformation_view.dart';

class _RetryingPhotoRepository implements TransformationPhotoRepository {
  final writes = <(TransformationPhotoSlot, TransformationPhoto)>[];

  @override
  Future<Map<TransformationPhotoSlot, TransformationPhoto>> load() async => {};

  @override
  Future<void> save(
    TransformationPhotoSlot slot,
    TransformationPhoto photo,
  ) async {
    writes.add((slot, photo));
    if (writes.length == 1) throw StateError('Offline');
  }
}

void main() {
  testWidgets('photo retry keeps the original pose, slot, and edits', (
    tester,
  ) async {
    final repository = _RetryingPhotoRepository();
    tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transformationPhotoRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: const Scaffold(
            body: SingleChildScrollView(child: TransformationView()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    tester.semantics.tap(find.semantics.byLabel('Edit after photo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('Front-1-weight')),
      '75.5',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Could not sync changes.'), findsWidgets);

    await tester.tap(find.byKey(const Key('checkin-done-cta')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Add back photo'), findsNWidgets(2));
    await tester.tap(find.text('Retry sync'));
    await tester.pumpAndSettle();

    expect(repository.writes, hasLength(2));
    expect(repository.writes[0].$1, (pose: 'Front', index: 1));
    expect(repository.writes[0].$2.weight, 75.5);
    expect(repository.writes[1], repository.writes[0]);
    expect(find.text('Changes synced to your account.'), findsOneWidget);
    expect(find.text('Add back photo'), findsNWidgets(2));
  });
}
