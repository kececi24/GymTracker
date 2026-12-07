import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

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
}
