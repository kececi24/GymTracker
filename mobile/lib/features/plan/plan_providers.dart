import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/notifications/device_push_service.dart';
import '../profile/data/profile_repository.dart';
import 'data/api_joint_workout_repository.dart';
import 'data/api_plan_repository.dart';
import 'data/plan_json.dart';
import 'data/plan_timezone.dart';
import 'domain/joint_workouts.dart';
import 'domain/plan_models.dart';
import 'domain/plan_repository.dart';

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => ApiPlanRepository(
    ref.watch(apiClientProvider),
    ref.watch(devicePushServiceProvider),
  ),
);

final jointWorkoutRepositoryProvider = Provider<JointWorkoutRepository>(
  (ref) => ApiJointWorkoutRepository(ref.watch(apiClientProvider)),
);

final planPreferencesLoaderProvider =
    Provider<Future<PlanPreferences> Function()>((ref) {
      final profiles = ref.watch(profileRepositoryProvider);
      return () async => planPreferencesFromProfile(await profiles.load());
    });

/// Registers this device for reminders after an invitation is accepted.
///
/// Scheduling a workout normally does this, but an invitee may never have
/// scheduled one. Accepting still succeeds when registration does not.
final acceptedInvitationRemindersProvider = Provider<Future<void> Function()>((
  ref,
) {
  final loadPreferences = ref.watch(planPreferencesLoaderProvider);
  final repository = ref.watch(planRepositoryProvider);
  return () async {
    try {
      final preferences = await loadPreferences();
      if (preferences.defaultReminderLeadMinutes > 0) {
        await repository.registerReminders();
      }
    } catch (_) {
      // The next app start or scheduled workout registers the device again.
    }
  };
});

final planLocalNowProvider = Provider<DateTime Function(String)>(
  (ref) => planLocalNow,
);
