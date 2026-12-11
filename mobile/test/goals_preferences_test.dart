import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/notifications/device_push_service.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/auth/auth_repository.dart';
import 'package:gymtracker/features/auth/auth_screen.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_models.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_repository.dart';
import 'package:gymtracker/features/goals_preferences/goals_preferences_screen.dart';
import 'package:gymtracker/features/goals_preferences/privacy_access_scene.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_screen.dart';
import 'package:gymtracker/features/profile/profile_page.dart';
import 'package:gymtracker/features/profile/profile_repository.dart';
import 'package:gymtracker/features/history/progress_repository.dart';
import 'package:gymtracker/features/workouts/workout_repository.dart';

import 'support/test_harness.dart' hide FakeProfileRepository;

class FakeProfileRepository extends ProfileRepository {
  FakeProfileRepository({Map<String, dynamic>? initialProfile})
    : _profile =
          initialProfile ??
          <String, dynamic>{
            'firebaseUid': 'uid-1',
            'displayName': 'Selim Efe',
            'onboardingCompleted': true,
          },
      super(Dio());

  Map<String, dynamic> _profile;
  Map<String, Object?>? lastOnboardingPayload;
  Map<String, Object?>? lastSavedProfile;

  @override
  Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_profile);

  @override
  Future<Map<String, dynamic>> save(Map<String, Object?> profile) async {
    lastSavedProfile = Map<String, Object?>.from(profile);
    _profile = {..._profile, ...profile};
    return Map<String, dynamic>.from(_profile);
  }

  @override
  Future<Map<String, dynamic>> completeOnboarding(
    Map<String, Object?> onboarding,
  ) async {
    lastOnboardingPayload = Map<String, Object?>.from(onboarding);
    _profile = {
      ...onboarding,
      'firebaseUid': 'uid-1',
      'onboardingCompleted': true,
    };
    return Map<String, dynamic>.from(_profile);
  }
}

class FakeGoalsPreferencesRepository extends GoalsPreferencesRepository {
  FakeGoalsPreferencesRepository({this.failLoads = false}) : super(Dio());

  bool failLoads;
  UserPreferences preferences = const UserPreferences(
    experienceLevel: 'Intermediate',
    availableEquipment: 'Full Gym',
    preferredTrainingStyles: 'Strength training',
    themePreference: 'dark',
    displayTimezone: 'Europe/Istanbul',
    workoutRemindersEnabled: true,
    defaultReminderLeadMinutes: 30,
    allowTracking: false,
    allowFriendRequests: true,
    allowWorkoutSharing: false,
  );
  final List<UserGoal> goals = [];
  final List<Map<String, Object?>> preferenceUpdates = [];
  final List<String?> reviewedStories = [];
  int acknowledgedStoryCount = 0;
  String goalSuggestion = 'Complete 15 consecutive push-ups';
  bool failGoalSuggestion = false;
  int goalSuggestionRequests = 0;

  @override
  Future<UserPreferences> loadPreferences() async {
    if (failLoads) throw StateError('offline');
    return preferences;
  }

  @override
  Future<UserPreferences> updatePreferences(Map<String, Object?> patch) async {
    preferenceUpdates.add(Map<String, Object?>.from(patch));
    preferences = preferences.copyWith(
      experienceLevel: patch['experienceLevel'] as String?,
      availableEquipment: patch['availableEquipment'] as String?,
      preferredTrainingStyles: patch['preferredTrainingStyles'] as String?,
      themePreference: patch['themePreference'] as String?,
      displayTimezone: patch['displayTimezone'] as String?,
      workoutRemindersEnabled: patch['workoutRemindersEnabled'] as bool?,
      defaultReminderLeadMinutes: patch['defaultReminderLeadMinutes'] as int?,
      allowTracking: patch['allowTracking'] as bool?,
      allowFriendRequests: patch['allowFriendRequests'] as bool?,
      allowWorkoutSharing: patch['allowWorkoutSharing'] as bool?,
    );
    return preferences;
  }

  @override
  Future<List<UserGoal>> listGoals() async {
    if (failLoads) throw StateError('offline');
    return List<UserGoal>.unmodifiable(goals);
  }

  @override
  Future<UserGoal> createGoal({
    required GoalType goalType,
    required String title,
    String? targetMetric,
    String? targetDate,
    bool? isPrimary,
  }) async {
    final created = UserGoal(
      id: 'goal-${goals.length + 1}',
      goalType: goalType,
      title: title,
      targetMetric: targetMetric,
      targetDate: targetDate,
      isPrimary: isPrimary ?? goals.isEmpty,
      isActive: true,
    );
    goals.add(created);
    return created;
  }

  @override
  Future<void> deleteGoal(String goalId) async {
    goals.removeWhere((g) => g.id == goalId);
  }

  @override
  Future<String> suggestGoal({CancelToken? cancelToken}) async {
    goalSuggestionRequests++;
    if (failGoalSuggestion) {
      throw StateError('AI unavailable');
    }
    return goalSuggestion;
  }

  @override
  Future<void> reviewGymStory({String? gymStory}) async {
    reviewedStories.add(gymStory);
  }

  @override
  Future<void> acknowledgeGymStoryViewed() async {
    acknowledgedStoryCount++;
  }
}

void main() {
  testWidgets(
    'register screen displays privacy notice and opens policy sheet',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            devicePushGatewayProvider.overrideWithValue(
              FakeDevicePushGateway(),
            ),
            connectivityMonitorProvider.overrideWith((ref) {
              final monitor = FakeConnectivityMonitor();
              ref.onDispose(monitor.dispose);
              return monitor;
            }),
            inMemoryWorkoutDatabaseOverride(),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const AuthScreen(initialRegistering: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final privacyNotice = find.byKey(const ValueKey('auth-privacy-notice'));
      expect(privacyNotice, findsOneWidget);

      await tester.ensureVisible(privacyNotice);
      await tester.tap(privacyNotice);
      await tester.pumpAndSettle();

      expect(find.text('PRIVACY POLICY & TERMS'), findsOneWidget);
      expect(find.text('No third-party ad tracking'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'onboarding keeps Age and Body separate, uses 3-type editable goals, optional photo, and post-summary native privacy scene',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeProfileRepo = FakeProfileRepository();
      final fakePrefsRepo = FakeGoalsPreferencesRepository();
      Map<String, dynamic>? completedProfile;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
            goalsPreferencesRepositoryProvider.overrideWithValue(fakePrefsRepo),
            devicePushGatewayProvider.overrideWithValue(
              FakeDevicePushGateway(),
            ),
            deviceIdStoreProvider.overrideWithValue(
              DeviceIdStore(
                readPersisted: () async => null,
                writePersisted: (_) async {},
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: OnboardingScreen(
              initialProfile: const {},
              fallbackDisplayName: 'Selim Efe',
              currentTheme: ThemeMode.dark,
              onThemePreview: (_) {},
              onComplete: (saved) => completedProfile = saved,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Age (separate)
      expect(find.text('HOW OLD ARE YOU?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 2: Body (separate) — defaults to cm and kg
      expect(find.text('YOUR HEIGHT AND WEIGHT'), findsOneWidget);
      expect(find.textContaining('175'), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('kg'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 3: 3-type structured goal track selection (template moves before summary)
      expect(find.text('CHOOSE YOUR MAIN GOAL'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-goal-hypertrophy')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('onboarding-goal-title')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 4: Dedicated Available Equipment page (no Experience Level or Styles)
      expect(find.text('AVAILABLE EQUIPMENT'), findsWidgets);
      expect(find.text('EXPERIENCE LEVEL'), findsNothing);
      expect(find.text('PREFERRED STYLES'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('onboarding-equip-full-gym')),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-equip-full-gym')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 5: Dedicated Preferred Styles page (separated from Equipment)
      expect(find.text('PREFERRED STYLES'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-style-bodybuilding')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 6: Optional Profile Photo right after Preferred Styles
      expect(find.text('ADD A PROFILE PHOTO'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding-pick-gallery')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-skip-photo')));
      await tester.pumpAndSettle();

      // Step 7: Editable Goal Template + Optional Gym History Story before Summary
      expect(find.text('GOAL & GYM HISTORY'), findsOneWidget);
      final goalField = find.byKey(const ValueKey('onboarding-goal-title'));
      expect(goalField, findsOneWidget);
      await tester.enterText(goalField, 'Upper body hypertrophy');
      final storyField = find.byKey(const ValueKey('onboarding-gym-story'));
      expect(storyField, findsOneWidget);
      await tester.enterText(
        storyField,
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 8: Summary
      expect(find.text('Upper body hypertrophy'), findsOneWidget);
      expect(find.text('Bodybuilding'), findsOneWidget);
      expect(find.text('AI review enabled'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      expect(fakeProfileRepo.lastOnboardingPayload, isNotNull);
      expect(
        fakeProfileRepo.lastOnboardingPayload!.containsKey('experienceLevel'),
        isFalse,
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['preferredTrainingStyles'],
        'Bodybuilding',
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['primaryGoalType'],
        'Hypertrophy',
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['primaryGoal'],
        'Upper body hypertrophy',
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['gymStory'],
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      );
      expect(fakePrefsRepo.reviewedStories, [
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      ]);

      // Step 7: Native Privacy & Tracking Scene AFTER Summary
      expect(find.text('YOUR PRIVACY, YOUR CONTROL'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-keep-all-private')),
      );
      await tester.pumpAndSettle();

      expect(fakePrefsRepo.preferenceUpdates, isNotEmpty);
      expect(fakePrefsRepo.preferenceUpdates.first['allowTracking'], false);
      expect(
        fakePrefsRepo.preferenceUpdates.first['allowFriendRequests'],
        false,
      );
      expect(
        fakePrefsRepo.preferenceUpdates.first['allowWorkoutSharing'],
        false,
      );

      // Step 8: Reminders & OS Permission with dynamic user lead time (15 min)
      expect(find.text('WORKOUT REMINDERS'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-lead-15')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('onboarding-enable-notifications')),
      );
      await tester.pumpAndSettle();

      expect(completedProfile, isNotNull);
      expect(completedProfile!['defaultReminderLeadMinutes'], 15);
      expect(completedProfile!['workoutRemindersEnabled'], true);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GoalsPreferencesScreen supports creating structured goals, retry on error, and 200% text scaling',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = FakeGoalsPreferencesRepository(failLoads: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsPreferencesRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const GoalsPreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // UC-02 E2: error state with Retry
      expect(find.text('RETRY'), findsOneWidget);
      fakeRepo.failLoads = false;
      await tester.tap(find.text('RETRY'));
      await tester.pumpAndSettle();

      // Add a Strength goal with custom text
      await tester.tap(find.byKey(const ValueKey('add-goal-button')));
      await tester.pumpAndSettle();
      final titleInput = find.byKey(const ValueKey('goal-title-input'));
      await tester.ensureVisible(titleInput);
      await tester.enterText(titleInput, 'Bench 100 kg');
      await tester.pumpAndSettle();
      final saveBtn = find.byKey(const ValueKey('goal-save-button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Bench 100 kg'), findsOneWidget);

      // Navigate to standalone native PrivacyAccessScreen
      final privacyTile = find.byKey(const ValueKey('open-privacy-scene-tile'));
      await tester.scrollUntilVisible(
        privacyTile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(privacyTile);
      await tester.pumpAndSettle();
      await tester.tap(privacyTile);
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyAccessScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AI goal suggestion is editable and saved only after explicit confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = FakeGoalsPreferencesRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsPreferencesRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const GoalsPreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('suggest-goal-button')));
      await tester.pumpAndSettle();

      expect(find.text('AI GOAL SUGGESTION'), findsOneWidget);
      final proposalInput = find.byKey(const Key('ai-request-input'));
      expect(proposalInput, findsOneWidget);
      expect(find.text(fakeRepo.goalSuggestion), findsOneWidget);

      await tester.enterText(proposalInput, 'Run 5 km without stopping');
      await tester.tap(find.byKey(const Key('ai-request-accept')));
      await tester.pumpAndSettle();

      // The proposal is not persisted by the AI request itself.
      expect(fakeRepo.goals, isEmpty);
      expect(find.text('REVIEW AI GOAL SUGGESTION'), findsOneWidget);
      final goalInput = find.byKey(const ValueKey('goal-title-input'));
      expect(goalInput, findsOneWidget);
      expect(find.text('Run 5 km without stopping'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('goal-save-button')),
      );
      await tester.tap(find.byKey(const ValueKey('goal-save-button')));
      await tester.pumpAndSettle();

      expect(fakeRepo.goalSuggestionRequests, 1);
      expect(fakeRepo.goals, hasLength(1));
      expect(fakeRepo.goals.single.title, 'Run 5 km without stopping');
      expect(find.text('Run 5 km without stopping'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AI goal failure keeps the manual goal workflow available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeRepo = FakeGoalsPreferencesRepository()
      ..failGoalSuggestion = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          goalsPreferencesRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: const GoalsPreferencesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('suggest-goal-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai-request-error')), findsOneWidget);
    expect(
      find.text('You can still add or edit a manual goal.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('ai-request-close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-goal-button')));
    await tester.pumpAndSettle();
    expect(find.text('ADD MANUAL GOAL'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'onboarding caches progress per user and resumes from saved step after restart',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = <String, String>{};
      final draftStore = OnboardingDraftStore(
        readRaw: (k) async => storage[k],
        writeRaw: (k, v) async => storage[k] = v,
        deleteRaw: (k) async => storage.remove(k),
      );

      Widget buildOnboardingFor(String uid) => ProviderScope(
        overrides: [
          onboardingDraftStoreProvider.overrideWithValue(draftStore),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
          goalsPreferencesRepositoryProvider.overrideWithValue(
            FakeGoalsPreferencesRepository(),
          ),
          devicePushGatewayProvider.overrideWithValue(FakeDevicePushGateway()),
          deviceIdStoreProvider.overrideWithValue(
            DeviceIdStore(
              readPersisted: () async => null,
              writePersisted: (_) async {},
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: OnboardingScreen(
            uid: uid,
            initialProfile: const {},
            fallbackDisplayName: 'Selim',
            currentTheme: ThemeMode.dark,
            onThemePreview: (_) {},
            onComplete: (_) {},
          ),
        ),
      );

      // User A progresses through Age -> Body -> Goal -> Equipment -> Preferred Styles -> Photo -> Goal & Gym History.
      await tester.pumpWidget(buildOnboardingFor('user-a'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-goal-strength')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      expect(find.text('AVAILABLE EQUIPMENT'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('onboarding-equip-full-gym')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      expect(find.text('PREFERRED STYLES'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('onboarding-skip-styles')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-skip-photo')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-goal-title')),
        'Bench 120 kg',
      );
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-gym-story')),
        'Two years of barbell strength training.',
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      expect(find.text('Bench 120 kg'), findsOneWidget);

      // Simulate app termination (unmount entire tree).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      // Reopen as User A -> resumes directly on Summary with cached story & goal!
      await tester.pumpWidget(buildOnboardingFor('user-a'));
      await tester.pumpAndSettle();
      expect(find.text('Bench 120 kg'), findsOneWidget);
      expect(
        find.text('Two years of barbell strength training.'),
        findsOneWidget,
      );

      // Go back one step -> custom goal & gym story inputs are intact!
      await tester.tap(find.byKey(const ValueKey('onboarding-back')));
      await tester.pumpAndSettle();
      expect(find.text('Bench 120 kg'), findsOneWidget);
      expect(
        find.text('Two years of barbell strength training.'),
        findsOneWidget,
      );

      // Reopen as User B -> isolated, starts cleanly on Step 1 (Age)!
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(buildOnboardingFor('user-b'));
      await tester.pumpAndSettle();
      expect(find.text('HOW OLD ARE YOU?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'onboarding preserves active light theme even when server profile defaults to dark',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var activeTheme = ThemeMode.light;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            onboardingDraftStoreProvider.overrideWithValue(
              OnboardingDraftStore(
                readRaw: (_) async => null,
                writeRaw: (_, _) async {},
                deleteRaw: (_) async {},
              ),
            ),
            profileRepositoryProvider.overrideWithValue(
              FakeProfileRepository(),
            ),
            goalsPreferencesRepositoryProvider.overrideWithValue(
              FakeGoalsPreferencesRepository(),
            ),
          ],
          child: StatefulBuilder(
            builder: (context, setModalState) => MaterialApp(
              themeMode: activeTheme,
              theme: buildGymTheme(Brightness.light),
              darkTheme: buildGymTheme(Brightness.dark),
              home: OnboardingScreen(
                uid: 'light-user',
                initialProfile: const {
                  'onboardingCompleted': false,
                  'themePreference': 'dark',
                },
                fallbackDisplayName: 'Selim',
                currentTheme: activeTheme,
                onThemePreview: (next) =>
                    setModalState(() => activeTheme = next),
                onComplete: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starts in light theme (did NOT snap back to dark!).
      expect(activeTheme, ThemeMode.light);
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('onboarding-screen'))),
        ).brightness,
        Brightness.light,
      );

      // Top-bar toggle switches smoothly to dark and back to light.
      await tester.tap(find.byKey(const ValueKey('onboarding-theme-toggle')));
      await tester.pumpAndSettle();
      expect(activeTheme, ThemeMode.dark);
      await tester.tap(find.byKey(const ValueKey('onboarding-theme-toggle')));
      await tester.pumpAndSettle();
      expect(activeTheme, ThemeMode.light);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfilePage displays gym story once, acknowledges it on backend, and hides on reload',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeProfileRepo = FakeProfileRepository(
        initialProfile: {
          'firebaseUid': 'uid-1',
          'displayName': 'Selim Efe',
          'experienceLevel': 'Beginner',
          'primaryGoal': 'Upper body hypertrophy',
          'gymStory': 'Three years of home dumbbell workouts.',
          'gymStoryProfileViewed': false,
          'onboardingCompleted': true,
        },
      );
      final fakePrefsRepo = FakeGoalsPreferencesRepository();

      Widget buildProfile() => ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
          goalsPreferencesRepositoryProvider.overrideWithValue(fakePrefsRepo),
          progressRepositoryProvider.overrideWithValue(
            FakeProgressRepository(),
          ),
          workoutRepositoryProvider.overrideWith(
            (ref) => FakeWorkoutRepository(
              ref.watch(localWorkoutRepositoryProvider),
            ),
          ),
          devicePushGatewayProvider.overrideWithValue(FakeDevicePushGateway()),
          connectivityMonitorProvider.overrideWith((ref) {
            final monitor = FakeConnectivityMonitor();
            ref.onDispose(monitor.dispose);
            return monitor;
          }),
          inMemoryWorkoutDatabaseOverride(),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: Scaffold(
            body: ProfilePage(
              themeMode: ThemeMode.dark,
              onThemeChanged: (_) {},
            ),
          ),
        ),
      );

      // First visit shows the gym story card and acknowledges it once.
      await tester.pumpWidget(buildProfile());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-gym-story-card')), findsOneWidget);
      expect(
        find.text('Three years of home dumbbell workouts.'),
        findsOneWidget,
      );
      expect(fakePrefsRepo.acknowledgedStoryCount, 1);

      // Dismiss hides it immediately.
      await tester.tap(find.byKey(const Key('profile-dismiss-gym-story')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-gym-story-card')), findsNothing);

      // Subsequent visit after backend persisted viewed=true never shows it again.
      fakeProfileRepo._profile['gymStoryProfileViewed'] = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(buildProfile());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-gym-story-card')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfilePage editing height and tapping SAVE PROFILE closes sheet cleanly without disposal assertion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeProfileRepo = FakeProfileRepository(
        initialProfile: {
          'firebaseUid': 'uid-1',
          'displayName': 'Selim Efe',
          'age': 23,
          'heightCm': 175.0,
          'weightKg': 75.0,
          'experienceLevel': 'Beginner',
          'primaryGoal': 'Upper body hypertrophy',
          'displayTimezone': 'Europe/Istanbul',
          'workoutRemindersEnabled': true,
          'defaultReminderLeadMinutes': 30,
          'onboardingCompleted': true,
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
            goalsPreferencesRepositoryProvider.overrideWithValue(
              FakeGoalsPreferencesRepository(),
            ),
            progressRepositoryProvider.overrideWithValue(
              FakeProgressRepository(),
            ),
            workoutRepositoryProvider.overrideWith(
              (ref) => FakeWorkoutRepository(
                ref.watch(localWorkoutRepositoryProvider),
              ),
            ),
            devicePushGatewayProvider.overrideWithValue(
              FakeDevicePushGateway(),
            ),
            connectivityMonitorProvider.overrideWith((ref) {
              final monitor = FakeConnectivityMonitor();
              ref.onDispose(monitor.dispose);
              return monitor;
            }),
            inMemoryWorkoutDatabaseOverride(),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: Scaffold(
              body: ProfilePage(
                themeMode: ThemeMode.dark,
                onThemeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to Edit profile button and open bottom sheet.
      final editBtn = find.text('EDIT PROFILE');
      await tester.scrollUntilVisible(
        editBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(editBtn);
      await tester.pumpAndSettle();
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Focus Height cm, change it to 182, then tap SAVE PROFILE.
      final heightField = find.byKey(const ValueKey('edit-profile-height'));
      expect(heightField, findsOneWidget);
      await tester.enterText(heightField, '182');
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('edit-profile-save'));
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(fakeProfileRepo.lastSavedProfile?['heightCm'], 182.0);
      expect(find.textContaining('182'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
