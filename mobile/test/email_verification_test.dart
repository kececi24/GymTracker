import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';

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

    await tester.tap(find.byKey(const ValueKey('forgot-password-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(authRepository.passwordResetEmailsSent, isEmpty);
  });
}
