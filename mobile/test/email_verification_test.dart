import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_harness.dart';

void main() {
  testWidgets(
    'registration gates unverified email accounts, supports resend, and continues once verified',
    (tester) async {
      final authRepository = FakeAuthRepository(requireEmailVerification: true);

      await tester.pumpWidget(buildTestApp(repository: authRepository));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('entry-create-account')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('auth-display-name')),
        'Efe',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'efe@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'secret123',
      );

      final submit = find.byKey(const ValueKey('auth-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsOneWidget,
      );
      expect(find.text('Verify your email'), findsOneWidget);
      expect(authRepository.verificationEmailsSent, 1);

      await tester.tap(find.byKey(const ValueKey('verify-resend-button')));
      await tester.pump();
      expect(authRepository.verificationEmailsSent, 2);
      expect(
        find.byKey(const ValueKey('verify-status-message')),
        findsOneWidget,
      );

      authRepository.markEmailVerified();
      await tester.tap(find.byKey(const ValueKey('verify-check-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('onboarding-flow')), findsOneWidget);
    },
  );

  testWidgets('forgot password sends a password reset email from sign-in', (
    tester,
  ) async {
    final authRepository = FakeAuthRepository();

    await tester.pumpWidget(buildTestApp(repository: authRepository));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'efe@example.com',
    );

    final forgotButton = find.byKey(const ValueKey('auth-forgot-password'));
    await tester.ensureVisible(forgotButton);
    await tester.tap(forgotButton);
    await tester.pumpAndSettle();

    expect(find.text('RESET PASSWORD'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forgot-password-submit')));
    await tester.pumpAndSettle();

    expect(authRepository.passwordResetEmailsSent, ['efe@example.com']);
    expect(
      find.byKey(const ValueKey('forgot-password-feedback')),
      findsOneWidget,
    );
  });
}
