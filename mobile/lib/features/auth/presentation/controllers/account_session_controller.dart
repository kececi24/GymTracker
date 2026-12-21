import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth_providers.dart';
import '../../domain/account_deletion_receipt.dart';
import '../../domain/account_session_actions.dart';
import 'auth_controller.dart';

final accountSessionControllerProvider =
    NotifierProvider<AccountSessionController, AccountDeletionReceipt?>(
      AccountSessionController.new,
    );

class AccountSessionController extends Notifier<AccountDeletionReceipt?> {
  @override
  AccountDeletionReceipt? build() => null;

  Future<String?> signOut() async {
    final session = ref.read(authControllerProvider.notifier);
    if (!session.beginSessionTransition()) {
      return 'An account operation is already in progress.';
    }

    var signedOut = false;
    try {
      await ref.read(accountSessionActionsProvider).signOut();
      signedOut = true;
      return null;
    } catch (_) {
      return 'Sign-out failed. Please try again.';
    } finally {
      session.finishSessionTransition(signedOut: signedOut);
    }
  }

  Future<AccountDeletionResult> deleteAccount({
    required String uid,
    String? password,
  }) async {
    final session = ref.read(authControllerProvider.notifier);
    if (!session.beginSessionTransition()) {
      return const AccountDeletionResult(
        errorMessage: 'An account operation is already in progress.',
      );
    }

    AccountDeletionReceipt? receipt;
    try {
      final result = await ref
          .read(accountSessionActionsProvider)
          .deleteAccount(uid: uid, password: password);
      receipt = result.receipt;
      return result;
    } finally {
      session.finishSessionTransition(
        signedOut: receipt != null,
        deletedUid: receipt == null ? null : uid,
      );
      if (receipt != null) {
        state = receipt;
      }
    }
  }

  void acknowledgeDeletion() {
    state = null;
  }
}
