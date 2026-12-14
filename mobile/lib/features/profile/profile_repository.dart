import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

@immutable
class AccountDeletionReceipt {
  const AccountDeletionReceipt({
    required this.deletionId,
    required this.status,
    required this.legalLogRetentionDays,
    this.completedAtUtc,
    this.erasedSummary = const {},
  });

  factory AccountDeletionReceipt.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['erasedSummary'];
    final summary = <String, int>{};
    if (rawSummary is Map) {
      for (final entry in rawSummary.entries) {
        final value = entry.value;
        if (entry.key is String && value is num) {
          summary[entry.key as String] = value.toInt();
        }
      }
    }

    final completedRaw = json['completedAtUtc'] as String?;
    return AccountDeletionReceipt(
      deletionId: (json['deletionId'] as String? ?? '').trim(),
      status: (json['status'] as String? ?? 'completed').trim(),
      legalLogRetentionDays:
          (json['legalLogRetentionDays'] as num?)?.toInt() ?? 1096,
      completedAtUtc: completedRaw == null
          ? null
          : DateTime.tryParse(completedRaw),
      erasedSummary: Map.unmodifiable(summary),
    );
  }

  final String deletionId;
  final String status;
  final int legalLogRetentionDays;
  final DateTime? completedAtUtc;
  final Map<String, int> erasedSummary;
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

class ProfileRepository {
  const ProfileRepository(this.client);
  final Dio client;

  Future<Map<String, dynamic>> load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to view your profile.');
    final token = await user.getIdToken();
    final response = await client.get<Map<String, dynamic>>(
      '/api/users/${Uri.encodeComponent(user.uid)}/profile',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> save(Map<String, Object?> profile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to edit your profile.');
    final token = await user.getIdToken();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/${Uri.encodeComponent(user.uid)}/profile',
      data: profile,
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> completeOnboarding(
    Map<String, Object?> onboarding,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to complete onboarding.');
    final token = await user.getIdToken();
    final response = await client.put<Map<String, dynamic>>(
      '/api/users/${Uri.encodeComponent(user.uid)}/onboarding',
      data: onboarding,
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return response.data!;
  }

  Future<AccountDeletionReceipt> deleteAccount({
    required String uid,
    required String idToken,
  }) async {
    final response = await client.delete<Map<String, dynamic>>(
      '/api/users/${Uri.encodeComponent(uid)}',
      options: Options(
        headers: {'Authorization': 'Bearer $idToken'},
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
      ),
    );
    return AccountDeletionReceipt.fromJson(
      response.data ?? const <String, dynamic>{},
    );
  }
}
