import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/notifications/device_push_service.dart';
import '../profile/data/profile_repository.dart';
import 'data/api_plan_repository.dart';
import 'data/plan_json.dart';
import 'data/plan_timezone.dart';
import 'domain/plan_models.dart';
import 'domain/plan_repository.dart';

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => ApiPlanRepository(
    ref.watch(apiClientProvider),
    ref.watch(devicePushServiceProvider),
  ),
);

final planPreferencesLoaderProvider =
    Provider<Future<PlanPreferences> Function()>((ref) {
      final profiles = ref.watch(profileRepositoryProvider);
      return () async => planPreferencesFromProfile(await profiles.load());
    });

final planLocalNowProvider = Provider<DateTime Function(String)>(
  (ref) => planLocalNow,
);
