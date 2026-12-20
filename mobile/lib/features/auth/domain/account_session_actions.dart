import 'account_deletion_receipt.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

class AccountDeletionResult {
  const AccountDeletionResult({
    this.receipt,
    this.errorMessage,
    this.cancelled = false,
  });

  final AccountDeletionReceipt? receipt;
  final String? errorMessage;
  final bool cancelled;

  bool get succeeded => receipt != null;
}

class AccountSessionActions {
  AccountSessionActions({
    required this.authRepository,
    required this.pauseWorkoutSync,
    required this.unregisterDevice,
    required this.clearAccountData,
    required this.clearDeletionData,
    required this.deleteRemoteAccount,
  });

  final AuthRepository authRepository;
  final Future<void> Function() pauseWorkoutSync;
  final Future<void> Function() unregisterDevice;
  final List<Future<void> Function(String uid)> clearAccountData;
  final List<Future<void> Function()> clearDeletionData;
  final Future<AccountDeletionReceipt> Function({
    required String uid,
    required String idToken,
  })
  deleteRemoteAccount;

  Future<void> signOut() async {
    final uid = authRepository.currentUser?.uid;
    await pauseWorkoutSync();
    await unregisterDevice();
    if (uid != null) {
      for (final clear in clearAccountData) {
        await clear(uid);
      }
    }
    await authRepository.signOut();
  }

  Future<AccountDeletionResult> deleteAccount({
    required String uid,
    String? password,
  }) async {
    final user = authRepository.currentUser;
    if (user == null || user.uid != uid || uid.trim().isEmpty) {
      return const AccountDeletionResult(
        errorMessage: 'Sign in again before deleting your account.',
      );
    }

    final AccountDeletionReceipt receipt;
    try {
      await pauseWorkoutSync();
      final freshToken = user.requiresPasswordForDeletion
          ? await authRepository.reauthenticateWithPassword(
              password: password ?? '',
            )
          : await authRepository.reauthenticateWithGoogle();
      receipt = await deleteRemoteAccount(uid: uid, idToken: freshToken);
    } on AuthCancelled {
      return const AccountDeletionResult(cancelled: true);
    } on AuthFailure catch (error) {
      return AccountDeletionResult(errorMessage: error.message);
    } catch (_) {
      return const AccountDeletionResult(
        errorMessage: 'Account deletion failed. Please try again.',
      );
    }

    // The server has already erased the account. Attempt every local cleanup
    // so an unavailable store cannot prevent the remaining work or the receipt.
    await _bestEffort(unregisterDevice);
    for (final clear in clearAccountData) {
      await _bestEffort(() => clear(uid));
    }
    for (final clear in clearDeletionData) {
      await _bestEffort(clear);
    }
    await _bestEffort(authRepository.signOut);
    return AccountDeletionResult(receipt: receipt);
  }

  static Future<void> _bestEffort(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // The other cleanup steps still need to run.
    }
  }
}
