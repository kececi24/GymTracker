import 'package:dio/dio.dart';

import '../../profile/data/profile_repository.dart';
import '../domain/account_deletion_receipt.dart';
import '../domain/auth_models.dart';

Future<AccountDeletionReceipt> deleteAccountViaProfileApi(
  ProfileRepository repository, {
  required String uid,
  required String idToken,
}) async {
  try {
    return await repository.deleteAccount(uid: uid, idToken: idToken);
  } on DioException catch (error) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      final message = (data['error'] as String).trim();
      if (message.isNotEmpty) {
        throw AuthFailure(message);
      }
    }
    throw AuthFailure(switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError =>
        'Could not reach the server. Check your connection and try again.',
      _ => 'Account deletion failed. Please try again.',
    });
  }
}
