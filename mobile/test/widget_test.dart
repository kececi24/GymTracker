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

    await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
    await tester.pump();
    expect(find.byKey(const Key('workout-hub-screen')), findsOneWidget);
    expect(find.byKey(const Key('workout-hub-log')), findsOneWidget);
    expect(find.byKey(const Key('workout-hub-create')), findsOneWidget);
    expect(find.byKey(const Key('workout-hub-library')), findsOneWidget);
    expect(find.byKey(const Key('workout-hub-coach')), findsOneWidget);
    final library = find.byKey(const Key('workout-hub-library'));
    final create = find.byKey(const Key('workout-hub-create'));
    expect(
      find.descendant(of: library, matching: find.text('Workout Library')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(library).dy,
      lessThan(tester.getTopLeft(create).dy),
    );

    await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('progress-screen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
    await tester.pumpAndSettle();
    await scrollProfileTo(tester, find.text('ahmet@example.com'));
    expect(find.text('ahmet@example.com'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dashboard-nav-Home')));
    await tester.pumpAndSettle();
    expect(find.text('GYMVIA'), findsOneWidget);
  });

  testWidgets('workout hub routes to the logger and resumes an active draft', (
    tester,
  ) async {
    await signIn(tester);

    await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('workout-hub-library')));
    await tester.pumpAndSettle();
    expect(find.text('No programs yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('workout-library-templates')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('explore-Total Strength')));
    await tester.pumpAndSettle();
    expect(find.text('EXERCISES'), findsOneWidget);
    await tester.tap(find.text('Start Workout'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-screen')), findsOneWidget);

    await tester.tap(find.byKey(const Key('dashboard-nav-Progress')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
    await tester.pump();
    expect(find.byKey(const Key('workout-hub-screen')), findsOneWidget);
    expect(find.text('Resume workout'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-hub-log')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-screen')), findsOneWidget);
  });

  testWidgets('workout hub opens the existing program editor', (tester) async {
    await signIn(tester);
    await tester.tap(find.byKey(const Key('dashboard-nav-Workout')));
    await tester.pump();

    // The workout cards have a repeating shine. Wait for the finite tab
    // transition, then scroll the control into the hit-testable viewport.
    await tester.pump(const Duration(milliseconds: 300));
    final createProgram = find.byKey(const Key('workout-hub-create'));
    await Scrollable.ensureVisible(
      tester.element(createProgram),
      alignment: .5,
    );
    await tester.pump();
    await tester.tap(createProgram.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('program-editor-screen')), findsOneWidget);
    expect(find.text('SAVE PROGRAM'), findsOneWidget);
  });

  testWidgets('profile sign out returns to the authentication screen', (
    tester,
  ) async {
    await signIn(tester);

    await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
    await tester.pumpAndSettle();
    final signOutCard = find.byKey(const ValueKey('profile-sign-out'));
    await scrollProfileTo(tester, signOutCard.hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(signOutCard);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('sign-out-sheet-title')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byKey(const ValueKey('sign-out-sheet-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-sign-out')), findsOneWidget);

    await tester.tap(signOutCard);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sign-out-sheet-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
  });
}
