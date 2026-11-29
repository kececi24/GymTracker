import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_harness.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();
  }

  Future<void> openSignIn(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('auth-entry-sign-in')));
    await tester.pumpAndSettle();
  }

  testWidgets('starts on the authentication screen', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const ValueKey('auth-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-entry-background')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-entry-glow')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-entry-grid')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('auth-entry-brand-title')),
      findsOneWidget,
    );
    expect(find.text('TRAIN · TRACK · TRANSFORM'), findsOneWidget);
    final logo = tester.widget<Image>(
      find.byKey(const ValueKey('auth-entry-logo-image')),
    );
    expect(
      (logo.image as AssetImage).assetName,
      'assets/images/biceps_logo.webp',
    );
    expect(
      find.byKey(const ValueKey('auth-entry-create-account')),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('auth-entry-create-account'))),
      const Size(286, 52),
    );
  });

  testWidgets('validates the sign-in form', (tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    expect(find.byKey(const ValueKey('auth-form-brand-logo')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pump();

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('switches to registration mode', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('auth-entry-create-account')));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-form-brand-logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
  });

  testWidgets('opens registration when the animated logo is tapped', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('auth-entry-logo')));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-display-name')), findsOneWidget);
  });

  testWidgets('runs the delayed brand shine without rendering errors', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const ValueKey('auth-entry-brand-title')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fits the entrance content on a compact viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester);

    expect(find.byKey(const ValueKey('auth-entry-logo-image')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('auth-entry-create-account')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('signs in and opens the navigation shell', (tester) async {
    await pumpApp(tester);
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
    expect(find.text('Hi, Ahmet'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('signs in with Google', (tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    final googleButton = find.byKey(const ValueKey('auth-google'));
    await tester.ensureVisible(googleButton);
    await tester.pumpAndSettle();
    await tester.tap(googleButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
    expect(find.text('Hi, Google'), findsOneWidget);
  });
}
