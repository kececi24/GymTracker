import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/domain/auth_models.dart';
import 'package:gymtracker/features/auth/presentation/controllers/password_reset_controller.dart';

import 'support/test_harness.dart';

void main() {
  Future<void> signInWithEmail(
    WidgetTester tester,
    FakeAuthRepository authRepository, {
    String email = 'efe@example.com',
  }) async {
    await tester.pumpWidget(buildTestApp(repository: authRepository));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('auth-email')), email);
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'secret123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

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

  testWidgets(
    'unverified sign-in lands on pending screen without auto-resending and enters app after verification',
    (tester) async {
      final authRepository = FakeAuthRepository(requireEmailVerification: true);

      await signInWithEmail(tester, authRepository);

      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsOneWidget,
      );
      expect(authRepository.verificationEmailsSent, 0);

      // Manual check before verifying stays on pending screen with guidance.
      await tester.tap(find.byKey(const ValueKey('verify-check-button')));
      await tester.pump();
      expect(
        find.text(
          'Your email is not verified yet. Open the link in your inbox and try again.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsOneWidget,
      );

      // Once verified, manual check proceeds into the main app shell.
      authRepository.markEmailVerified();
      await tester.tap(find.byKey(const ValueKey('verify-check-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
    },
  );

  testWidgets(
    'email verification screen automatically detects verification on app resume',
    (tester) async {
      final authRepository = FakeAuthRepository(requireEmailVerification: true);

      await signInWithEmail(tester, authRepository);
      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsOneWidget,
      );

      authRepository.markEmailVerified();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
    },
  );

  testWidgets(
    'signing out from the email verification screen returns to entry screen',
    (tester) async {
      final authRepository = FakeAuthRepository(requireEmailVerification: true);

      await signInWithEmail(tester, authRepository);
      expect(
        find.byKey(const ValueKey('email-verification-screen')),
        findsOneWidget,
      );

      final signOutButton = find.byKey(
        const ValueKey('verify-sign-out-button'),
      );
      await tester.ensureVisible(signOutButton);
      await tester.tap(signOutButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(authRepository.currentUser, isNull);
      expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);
    },
  );

  testWidgets('resend verification surfaces Firebase errors to the user', (
    tester,
  ) async {
    final authRepository = FakeAuthRepository(
      requireEmailVerification: true,
      sendVerificationError: const AuthFailure(
        'Too many attempts. Please try again later.',
      ),
    );

    await signInWithEmail(tester, authRepository);
    await tester.tap(find.byKey(const ValueKey('verify-resend-button')));
    await tester.pump();

    expect(
      find.text('Too many attempts. Please try again later.'),
      findsOneWidget,
    );
    expect(authRepository.verificationEmailsSent, 0);
  });

  testWidgets('Google sign-in bypasses the email verification gate', (
    tester,
  ) async {
    final authRepository = FakeAuthRepository(requireEmailVerification: true);

    await tester.pumpWidget(buildTestApp(repository: authRepository));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();

    final googleButton = find.byKey(const ValueKey('auth-google'));
    await tester.ensureVisible(googleButton);
    await tester.tap(googleButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('email-verification-screen')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('app-shell')), findsOneWidget);
  });

  testWidgets(
    'forgot password navigates to ForgotPasswordScreen -> EmailSentScreen with cooldown and resend',
    (tester) async {
      var now = DateTime(2026, 12, 11, 12, 0, 0);
      final authRepository = FakeAuthRepository(
        passwordResetCooldown: const Duration(seconds: 2),
        now: () => now,
      );

      await tester.pumpWidget(
        buildTestApp(repository: authRepository, passwordResetClock: () => now),
      );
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

      expect(
        find.byKey(const ValueKey('forgot-password-screen')),
        findsOneWidget,
      );
      expect(find.text('Reset your password'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('forgot-password-submit')));
      await tester.pumpAndSettle();

      expect(authRepository.passwordResetEmailsSent, ['efe@example.com']);
      expect(find.byKey(const ValueKey('email-sent-screen')), findsOneWidget);
      expect(find.text('Check your email'), findsOneWidget);
      expect(
        find.text('We sent a reset link if an account exists for'),
        findsOneWidget,
      );
      expect(find.text('e**@example.com'), findsOneWidget);
      expect(find.text('Open the link to set a new password.'), findsOneWidget);
      expect(find.byIcon(Icons.mark_email_unread_outlined), findsOneWidget);
      expect(find.text('Resend in 0:02'), findsOneWidget);

      // Cooldown disables immediate resend.
      final resendButton = find.byKey(const ValueKey('email-sent-resend'));
      await tester.ensureVisible(resendButton);
      await tester.tap(resendButton);
      await tester.pump();
      expect(authRepository.passwordResetEmailsSent, hasLength(1));

      // Advance clock past the 2-second cooldown and resend from EmailSentScreen.
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(resendButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(authRepository.passwordResetEmailsSent, [
        'efe@example.com',
        'efe@example.com',
      ]);
      expect(find.text('Reset link sent again'), findsOneWidget);

      // Drain the 3-second resent banner timer cleanly before test teardown.
      now = now.add(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets('forgot password surfaces errors when sending reset fails', (
    tester,
  ) async {
    final authRepository = FakeAuthRepository(
      passwordResetError: const AuthFailure(
        'Check your connection and try again.',
      ),
    );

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

    expect(
      find.byKey(const ValueKey('forgot-password-screen')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('forgot-password-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('forgot-password-error')), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(find.byKey(const ValueKey('email-sent-screen')), findsNothing);
    expect(authRepository.passwordResetEmailsSent, isEmpty);
  });

  test('formatCooldownLabel formats cooldown as mm:ss', () {
    expect(formatCooldownLabel(120), 'Resend in 2:00');
    expect(formatCooldownLabel(119), 'Resend in 1:59');
    expect(formatCooldownLabel(60), 'Resend in 1:00');
    expect(formatCooldownLabel(59), 'Resend in 0:59');
    expect(formatCooldownLabel(5), 'Resend in 0:05');
    expect(formatCooldownLabel(0), 'Resend in 0:00');
  });
}
