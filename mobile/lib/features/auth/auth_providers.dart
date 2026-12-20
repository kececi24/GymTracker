import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/notifications/device_push_service.dart';
import '../../core/storage/collage_export.dart';
import '../../core/storage/local_workout_repository.dart';
import '../../core/sync/workout_sync_service.dart';
import '../coach/data/coach_repository.dart';
import '../onboarding/data/onboarding_draft_store.dart';
import '../profile/data/profile_repository.dart';
import 'data/account_deletion_api.dart';
import 'data/firebase_auth_repository.dart';
import 'data/password_reset_cooldown_store.dart';
import 'domain/account_session_actions.dart';
import 'domain/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(apiClient: ref.watch(apiClientProvider)),
);

final passwordResetCooldownStoreProvider = Provider<PasswordResetCooldownStore>(
  (ref) => PasswordResetCooldownStore(),
);

final savedCollageCleanerProvider = Provider<Future<void> Function()>(
  (ref) => deleteSavedCollage,
);

final accountSessionActionsProvider = Provider<AccountSessionActions>(
  (ref) => AccountSessionActions(
    authRepository: ref.watch(authRepositoryProvider),
    pauseWorkoutSync: () =>
        ref.read(workoutSyncServiceProvider).setActiveUser(null),
    unregisterDevice: () =>
        ref.read(devicePushServiceProvider).unregisterOnSignOut(),
    clearAccountData: [
      (uid) => ref.read(localWorkoutRepositoryProvider).clearAccountData(uid),
      (uid) => ref.read(onboardingDraftStoreProvider).clear(uid),
      (uid) => ref.read(coachLinkStoreProvider).clearAccountData(uid),
    ],
    clearDeletionData: [
      () => ref.read(passwordResetCooldownStoreProvider).clear(),
      () => ref.read(savedCollageCleanerProvider)(),
      () async {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      },
    ],
    deleteRemoteAccount: ({required uid, required idToken}) =>
        deleteAccountViaProfileApi(
          ref.read(profileRepositoryProvider),
          uid: uid,
          idToken: idToken,
        ),
  ),
);
