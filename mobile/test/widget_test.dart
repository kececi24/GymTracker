import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_harness.dart';

void main() {
  Future<void> signIn(WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();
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
  }

  Future<void> scrollProfileTo(WidgetTester tester, Finder target) async {
    final profileScrollable = find.descendant(
      of: find.byKey(const Key('profile-screen')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(target, 300, scrollable: profileScrollable);
  }

  testWidgets('bottom navigation switches between primary pages', (
    tester,
  ) async {
    await signIn(tester);

    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-screen')), findsOneWidget);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('PROGRESS'), findsWidgets);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await scrollProfileTo(tester, find.text('ahmet@example.com'));
    expect(find.text('ahmet@example.com'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('GYMTRACKER'), findsOneWidget);
  });

  testWidgets('profile sign out returns to the authentication screen', (
    tester,
  ) async {
    await signIn(tester);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final signOutCard = find.byKey(const ValueKey('profile-sign-out'));
    await scrollProfileTo(tester, signOutCard.hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(signOutCard);
    await tester.pumpAndSettle();

    expect(find.text('Sign out?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
  });
}
