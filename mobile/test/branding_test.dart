import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/presentation/widgets/animated_gym_tracker_brand.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/age_and_sex_step_screen.dart';
import 'package:gymtracker/features/profile/domain/friend_sharing_models.dart';
import 'package:gymtracker/features/coach/presentation/screens/coach_chat_screen.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_hub_screen.dart';
import 'package:gymtracker/features/workouts/presentation/screens/workout_library_screen.dart';

import 'support/test_harness.dart';

void main() {
  void setViewport(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  test('default friend display name uses GymVia branding', () {
    expect(friendDisplayName(''), 'GymVia user');
    expect(friendDisplayName('   '), 'GymVia user');
    expect(friendDisplayName('Ada'), 'Ada');
  });

  testWidgets('app title and auth flows display GymVia branding', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(buildTestApp());
    await tester.pump(const Duration(milliseconds: 300));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'GymVia');
    expect(find.text('GYMVIA', findRichText: true), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Create a GymVia account',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('GymTracker', findRichText: true), findsNothing);
    expect(find.textContaining('GYMTRACKER', findRichText: true), findsNothing);

    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();

    expect(find.text('GymVia', findRichText: true), findsWidgets);
    expect(find.textContaining('New to GymVia?'), findsOneWidget);
    expect(find.textContaining('GymTracker', findRichText: true), findsNothing);

    final toggle = find.byKey(const ValueKey('auth-toggle-mode'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      find.textContaining("By creating an account, you agree to GymVia's "),
      findsOneWidget,
    );
    expect(find.textContaining('GymTracker', findRichText: true), findsNothing);
    handle.dispose();
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'renamed brand surfaces render cleanly in ${brightness.name} theme at 2x text scale',
      (tester) async {
        setViewport(tester, size: const Size(390, 844), textScale: 2.0);
        final theme = buildGymTheme(brightness);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    AnimatedGymTrackerBrand(
                      logoAsset: 'assets/images/biceps_logo.webp',
                      onLogoTap: () {},
                    ),
                    const SizedBox(height: 16),
                    const AnimatedGymTrackerBrand(
                      logoAsset: 'assets/images/biceps_logo.webp',
                      compact: true,
                    ),
                    const SizedBox(height: 16),
                    AgeAndSexStepScreen(
                      age: 24,
                      sex: 'male',
                      scale: 1.0,
                      onAgeChanged: (_) {},
                      onSelectSex: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('GYMVIA', findRichText: true), findsWidgets);
        expect(find.text('GymVia', findRichText: true), findsWidgets);
        expect(
          find.text('You must be at least 16 to use GymVia.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: WorkoutHubScreen(
                onLogWorkout: () {},
                onCreateProgram: () {},
                onBrowseWorkouts: () {},
                onOpenCoach: () {},
                hasDraft: false,
                isVisible: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('GYMVIA'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: WorkoutLibraryScreen(
                onBack: () {},
                onStart: (_) {},
                programs: const [],
                history: const [],
                onEdit: (_) {},
                onCreate: () {},
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('GYMVIA'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: theme,
              home: CoachChatScreen(onReviewProgram: (_) {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('GYMVIA COACH'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
