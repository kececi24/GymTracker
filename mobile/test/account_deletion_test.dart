import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/features/auth/password_reset_cooldown_store.dart';
import 'package:gymtracker/features/profile/domain/account_deletion_receipt.dart';

import 'support/test_harness.dart';

void main() {
  Future<void> openProfileDeleteSheet(WidgetTester tester) async {
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    final profileScrollable = find.descendant(
      of: find.byKey(const Key('profile-screen')),
      matching: find.byType(Scrollable),
    );
    final deleteCard = find.byKey(const ValueKey('profile-delete-account'));
    await tester.scrollUntilVisible(
      deleteCard,
      300,
      scrollable: profileScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-sign-out')), findsOneWidget);
    expect(deleteCard, findsOneWidget);

    await tester.tap(deleteCard);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('delete-account-sheet-title')),
      findsOneWidget,
    );
  }

  testWidgets(
    'email/password account deletion validates password, calls backend, clears local stores, and shows legal receipt',
    (tester) async {
      final authRepository = FakeAuthRepository(
        expectedReauthPassword: 'CorrectPassword1!',
      );
      final profileRepository = FakeProfileRepository(
        deleteReceipt: const AccountDeletionReceipt(
          deletionId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
          status: 'completed',
          legalLogRetentionDays: 1096,
        ),
      );
      final cooldownStore = PasswordResetCooldownStore.inMemory();
      await cooldownStore.save(
        'ahmet@example.com',
        DateTime.now().add(const Duration(minutes: 1)),
      );
      expect(cooldownStore.lastEmail, 'ahmet@example.com');

      await tester.pumpWidget(
        buildTestApp(
          repository: authRepository,
          profileRepository: profileRepository,
          passwordResetCooldownStore: cooldownStore,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'ahmet@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'CorrectPassword1!',
      );
      await tester.tap(find.byKey(const ValueKey('auth-submit')));
      await tester.pumpAndSettle();

      await openProfileDeleteSheet(tester);

      // Password-only field must be displayed.
      final passwordField = find.byKey(
        const ValueKey('delete-account-password-field'),
      );
      expect(passwordField, findsOneWidget);

      // Wrong password must fail without calling backend or signing out.
      await tester.enterText(passwordField, 'WrongPassword!');
      await tester.tap(find.byKey(const ValueKey('delete-account-confirm')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('delete-account-error-banner')),
        findsOneWidget,
      );
      expect(profileRepository.deletedAccounts, isEmpty);
      expect(authRepository.currentUser, isNotNull);

      // Correct password succeeds, deletes via backend, clears cooldown store, signs out, and shows receipt.
      await tester.enterText(passwordField, 'CorrectPassword1!');
      await tester.tap(find.byKey(const ValueKey('delete-account-confirm')));
      await tester.pumpAndSettle();

      expect(authRepository.passwordReauthCalls, 2);
      expect(profileRepository.deletedAccounts, hasLength(1));
      expect(profileRepository.deletedAccounts.single.$1, 'test-uid');
      expect(
        profileRepository.deletedAccounts.single.$2,
        'fresh-password-token',
      );
      expect(cooldownStore.lastEmail, isNull);
      expect(authRepository.currentUser, isNull);

      expect(
        find.byKey(const ValueKey('account-deleted-dialog')),
        findsOneWidget,
      );
      expect(find.text('ACCOUNT DELETED'), findsOneWidget);
      // Internal audit log ID must never be exposed to the user.
      expect(find.text('aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'), findsNothing);
      expect(find.text('Copy ID'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('account-deleted-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('entry-screen')), findsOneWidget);
    },
  );

  testWidgets(
    'Google-only account shows Google re-authentication button instead of password field',
    (tester) async {
      final authRepository = FakeAuthRepository();
      final profileRepository = FakeProfileRepository();

      await tester.pumpWidget(
        buildTestApp(
          repository: authRepository,
          profileRepository: profileRepository,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auth-google')));
      await tester.pumpAndSettle();

      await openProfileDeleteSheet(tester);

      // No password box for Google-only users.
      expect(
        find.byKey(const ValueKey('delete-account-password-field')),
        findsNothing,
      );
      expect(find.text('VERIFY WITH GOOGLE'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('delete-account-confirm')));
      await tester.pumpAndSettle();

      expect(authRepository.googleReauthCalls, 1);
      expect(profileRepository.deletedAccounts, hasLength(1));
      expect(profileRepository.deletedAccounts.single.$1, 'google-uid');
      expect(profileRepository.deletedAccounts.single.$2, 'fresh-google-token');
      expect(
        find.byKey(const ValueKey('account-deleted-dialog')),
        findsOneWidget,
      );
      expect(find.text('Copy ID'), findsNothing);
    },
  );
}
