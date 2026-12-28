import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/presentation/widgets/animated_gym_tracker_brand.dart';

import 'support/test_harness.dart';

void main() {
  testWidgets('compact auth brand keeps the entry shine delay and logo size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGymTheme(Brightness.dark),
        home: const Scaffold(
          body: AnimatedGymTrackerBrand(
            logoAsset: 'assets/images/biceps_logo.webp',
            compact: true,
          ),
        ),
      ),
    );

    final brand = find.byType(AnimatedGymTrackerBrand);
    final logo = find
        .descendant(of: brand, matching: find.byType(Container))
        .first;
    final shine = find
        .descendant(of: brand, matching: find.byType(Opacity))
        .first;
    expect(tester.getSize(logo), const Size(86, 86));
    expect(tester.widget<Opacity>(shine).opacity, 0);

    await tester.pump(const Duration(milliseconds: 1499));
    expect(tester.widget<Opacity>(shine).opacity, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<Opacity>(shine).opacity, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> openSignIn(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();
  }

  testWidgets('starts on the opening entry screen', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);
    expect(find.byType(AnimatedGymTrackerBrand), findsOneWidget);
    expect(find.text('TRAIN · TRACK · TRANSFORM'), findsOneWidget);
    expect(
      find.text(
        'Build your dream physique. Track your progress. Get results faster.',
      ),
      findsOneWidget,
    );
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
    expect(find.text('Already have an account? Sign in'), findsOneWidget);
  });

  testWidgets('opens registration mode from Create Account', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('entry-create-account')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('auth-screen')), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Just a few details to get started.'), findsOneWidget);
    expect(find.text('Plan, log, and review your training.'), findsNothing);
    expect(find.text('Name'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
  });

  testWidgets('validates the sign-in form', (tester) async {
    await openSignIn(tester);

    expect(find.byKey(const ValueKey('auth-screen')), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Plan, log, and review your training.'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pump();

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('switches to registration mode', (tester) async {
    await openSignIn(tester);

    final toggle = find.byKey(const ValueKey('auth-toggle-mode'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
  });

  testWidgets('signs in and opens the navigation shell', (tester) async {
    await openSignIn(tester);

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ahmet@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'secret123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
    expect(find.text('GYMVIA'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('signs in with Google', (tester) async {
    await openSignIn(tester);

    final googleButton = find.byKey(const ValueKey('auth-google'));
    await tester.ensureVisible(googleButton);
    await tester.pumpAndSettle();
    await tester.tap(googleButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
    expect(find.text('GYMVIA'), findsOneWidget);
  });
}
