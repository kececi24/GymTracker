import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/notifications/device_push_service.dart';
import 'package:gymtracker/core/storage/local_workout_repository.dart';
import 'package:gymtracker/core/sync/connectivity_monitor.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/time/device_timezone.dart';
import 'package:gymtracker/core/widgets/muscle_map.dart';
import 'package:gymtracker/features/auth/auth_providers.dart';
import 'package:gymtracker/features/auth/presentation/screens/auth_screen.dart';
import 'package:gymtracker/features/profile/domain/goals_preferences_models.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/profile/presentation/screens/goals_preferences_screen.dart';
import 'package:gymtracker/features/profile/presentation/widgets/goals_preferences_fields.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_screen.dart';
import 'package:gymtracker/features/profile/presentation/screens/profile_screen.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';
import 'package:gymtracker/features/profile/domain/weight_formatters.dart';
import 'package:gymtracker/features/progress/data/progress_repository.dart';
import 'package:gymtracker/features/progress/domain/progress_models.dart';
import 'package:gymtracker/features/workouts/data/workout_repository.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/test_harness.dart' hide FakeProfileRepository;

class FakeLegalUrlLauncher extends UrlLauncherPlatform {
  final launchedUrls = <String>[];
  final launchModes = <PreferredLaunchMode>[];

  @override
  get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    launchModes.add(options.mode);
    return true;
  }
}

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
  Future<Map<String, dynamic>> Function(Map<String, Object?> profile)?
  saveOverride;

  @override
  Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_profile);

  @override
  Future<Map<String, dynamic>> save(Map<String, Object?> profile) async {
    lastSavedProfile = Map<String, Object?>.from(profile);
    if (saveOverride != null) {
      return saveOverride!(profile);
    }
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
    allowFriendRequests: false,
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
      allowFriendRequests: patch['allowFriendRequests'] as bool?,
      allowWorkoutSharing: patch['allowWorkoutSharing'] as bool?,
      friendRequestsPromptAnswered:
          patch['friendRequestsPromptAnswered'] as bool?,
      workoutSharingPromptDismissed:
          patch['workoutSharingPromptDismissed'] as bool?,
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

Future<void> _selectGoalsPreferencesView(
  WidgetTester tester, {
  required bool preferences,
}) async {
  final mode = preferences ? 'preferences' : 'goals';
  await tester.tap(find.byKey(Key('goals-preferences-mode-$mode')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('register screen has inline privacy and terms links', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final previousLauncher = UrlLauncherPlatform.instance;
    final launcher = FakeLegalUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previousLauncher);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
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
          home: const AuthScreen(initialRegistering: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final legalNotice = find.byKey(const ValueKey('auth-legal-notice'));
    expect(legalNotice, findsOneWidget);
    expect(find.byKey(const ValueKey('auth-privacy-notice')), findsNothing);
    await tester.ensureVisible(legalNotice);
    await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
    await tester.pump();
    await tester.tapOnText(find.textRange.ofSubstring('Terms of Use'));
    await tester.pump();

    expect(launcher.launchedUrls, [
      'https://gymvia.app/privacy-policy/',
      'https://gymvia.app/terms-of-use/',
    ]);
    expect(launcher.launchModes, [
      PreferredLaunchMode.platformDefault,
      PreferredLaunchMode.platformDefault,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'onboarding follows 8-step order (Goal -> Sex & Body -> Level -> Story -> Age -> Equipment -> Styles -> Summary) with no privacy step or premature save',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      final fakeProfileRepo = FakeProfileRepository();
      final fakePrefsRepo = FakeGoalsPreferencesRepository();
      Map<String, dynamic>? completedProfile;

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
            profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
            goalsPreferencesRepositoryProvider.overrideWithValue(fakePrefsRepo),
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

      // Step 1: Default Goal tracks only (no free-text goal title input)
      expect(find.text('CHOOSE YOUR MAIN GOAL'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding-goal-title')), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-goal-hypertrophy')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 2: Body details (defaults to cm/kg for TR locale, height slider present)
      expect(find.text('YOUR BODY DETAILS'), findsOneWidget);
      expect(find.textContaining('175'), findsOneWidget);
      expect(find.text('75 kg'), findsOneWidget);
      expect(find.text('KG'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboarding-height-slider')),
        findsOneWidget,
      );
      final maleCard = find.byKey(const ValueKey('onboarding-sex-male'));
      final femaleCard = find.byKey(const ValueKey('onboarding-sex-female'));
      expect(
        tester
            .widget<MuscleMap>(
              find.descendant(of: maleCard, matching: find.byType(MuscleMap)),
            )
            .gender,
        BodyGender.male,
      );
      expect(
        tester
            .widget<MuscleMap>(
              find.descendant(of: femaleCard, matching: find.byType(MuscleMap)),
            )
            .gender,
        BodyGender.female,
      );
      expect(
        find.descendant(
          of: femaleCard,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-sex-female')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: femaleCard,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 3: Experience Level (3 levels)
      expect(find.text('EXPERIENCE LEVEL'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-level-intermediate')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 4: Conversational Gym Story (optional: starts as SKIP FOR NOW, switches to CONTINUE when filled)
      expect(find.text('TELL YOUR COACH'), findsOneWidget);
      expect(find.text('QUICK PROMPTS'), findsOneWidget);
      expect(find.text('SKIP FOR NOW'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-story-chip-0')));
      await tester.pumpAndSettle();
      final storyField = find.byKey(const ValueKey('onboarding-gym-story'));
      expect(
        tester.widget<TextField>(storyField).controller!.text,
        'Returning after a break and rebuilding consistency.',
      );
      await tester.tap(
        find.byKey(const ValueKey('onboarding-story-editor-done')),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONTINUE'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-story-chip-0')));
      await tester.pumpAndSettle();
      expect(find.text('SKIP FOR NOW'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-story-chip-0')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(storyField).controller!.text,
        'Returning after a break and rebuilding consistency.',
      );
      await tester.enterText(
        storyField,
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('onboarding-story-editor-done')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 5: Age (separate step)
      expect(find.text('HOW OLD ARE YOU?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 6: Available Equipment
      expect(find.text('AVAILABLE EQUIPMENT'), findsWidgets);
      await tester.ensureVisible(
        find.byKey(const ValueKey('onboarding-equip-full-gym')),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-equip-full-gym')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // Step 7: Preferred Styles (dynamic SKIP FOR NOW -> CONTINUE) leads directly to Summary
      expect(find.text('PREFERRED STYLES'), findsWidgets);
      expect(find.text('SKIP FOR NOW'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('onboarding-style-bodybuilding')),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONTINUE'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();

      // No Privacy & Access step, no Keep All Private button, and no premature API save before FINISH SETUP!
      expect(find.text('YOUR PRIVACY, YOUR CONTROL'), findsNothing);
      expect(
        find.byKey(const ValueKey('onboarding-keep-all-private')),
        findsNothing,
      );
      expect(fakeProfileRepo.lastOnboardingPayload, isNull);
      expect(fakePrefsRepo.preferenceUpdates, isEmpty);

      // Step 8: Review & Finish (no Privacy & access summary panel, single atomic commit)
      expect(find.text("YOU'RE ALL SET"), findsOneWidget);
      expect(find.text('Privacy & access'), findsNothing);
      expect(find.text('Build muscle and training volume'), findsOneWidget);
      expect(find.text('Bodybuilding'), findsOneWidget);
      expect(find.text('AI review enabled'), findsOneWidget);
      final lead15 = find.byKey(const ValueKey('onboarding-lead-15'));
      await tester.scrollUntilVisible(
        lead15,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(lead15);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('onboarding-finish')));
      await tester.pumpAndSettle();

      expect(fakeProfileRepo.lastOnboardingPayload, isNotNull);
      expect(fakeProfileRepo.lastOnboardingPayload!['sex'], 'female');
      expect(
        fakeProfileRepo.lastOnboardingPayload!['experienceLevel'],
        'Intermediate',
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
        'Build muscle and training volume',
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['gymStory'],
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!.containsKey('allowTracking'),
        isFalse,
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!.containsKey(
          'allowFriendRequests',
        ),
        isFalse,
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!.containsKey(
          'allowWorkoutSharing',
        ),
        isFalse,
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['defaultReminderLeadMinutes'],
        15,
      );
      expect(
        fakeProfileRepo.lastOnboardingPayload!['workoutRemindersEnabled'],
        true,
      );
      expect(fakePrefsRepo.reviewedStories, [
        'Trained 3x/week for 1 year, focusing on shoulder-friendly lifts.',
      ]);
      expect(completedProfile, isNotNull);
      expect(completedProfile!['onboardingCompleted'], true);
      expect(completedProfile!['sex'], 'female');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('onboarding initializes imperial units for US locale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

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
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
          goalsPreferencesRepositoryProvider.overrideWithValue(
            FakeGoalsPreferencesRepository(),
          ),
        ],
        child: MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: OnboardingScreen(
            initialProfile: const {},
            fallbackDisplayName: 'Alex',
            currentTheme: ThemeMode.dark,
            onThemePreview: (_) {},
            onComplete: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('onboarding-goal-strength')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
    await tester.pumpAndSettle();

    expect(find.text('YOUR BODY DETAILS'), findsOneWidget);
    expect(find.textContaining('ft'), findsWidgets);
    expect(find.textContaining('lb'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'onboarding sends FatLoss and OverallFitness as real primaryGoalType without remapping to Endurance',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);

      for (final (keyName, expectedType, expectedTitle) in const [
        ('fatloss', 'FatLoss', 'Lose body fat'),
        ('overallfitness', 'OverallFitness', 'Improve overall fitness'),
      ]) {
        final fakeProfileRepo = FakeProfileRepository();
        final fakePrefsRepo = FakeGoalsPreferencesRepository();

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
              profileRepositoryProvider.overrideWithValue(fakeProfileRepo),
              goalsPreferencesRepositoryProvider.overrideWithValue(
                fakePrefsRepo,
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: OnboardingScreen(
                key: ValueKey(keyName),
                initialProfile: const {},
                fallbackDisplayName: 'Alex',
                currentTheme: ThemeMode.dark,
                onThemePreview: (_) {},
                onComplete: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final goalTile = find.byKey(ValueKey('onboarding-goal-$keyName'));
        await tester.ensureVisible(goalTile);
        await tester.tap(goalTile);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('onboarding-sex-male')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('onboarding-level-beginner')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        // Skip story, keep age
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        // Equipment
        await tester.tap(
          find.byKey(const ValueKey('onboarding-equip-full-gym')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();

        // Skip styles -> lands directly on summary -> finish
        await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('onboarding-finish')));
        await tester.pumpAndSettle();

        expect(
          fakeProfileRepo.lastOnboardingPayload?['primaryGoalType'],
          expectedType,
        );
        expect(
          fakeProfileRepo.lastOnboardingPayload?['primaryGoal'],
          expectedTitle,
        );
        expect(tester.takeException(), isNull);
      }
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
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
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

      Material sectionMaterial(String title) {
        final card = find.ancestor(
          of: find.text(title),
          matching: find.byType(PreferencesSectionCard),
        );
        expect(card, findsOneWidget);
        return tester.widget<Material>(
          find.descendant(of: card, matching: find.byType(Material)).first,
        );
      }

      expect(find.text('EXPERIENCE LEVEL'), findsOneWidget);
      expect(find.text('MANUAL TRAINING GOALS'), findsNothing);
      expect(find.text('DISPLAY TIMEZONE'), findsNothing);
      final sectionCards = <Material>{};
      for (final title in [
        'EXPERIENCE LEVEL',
        'AVAILABLE EQUIPMENT',
        'TRAINING STYLES (OPTIONAL, UP TO 3)',
        'WORKOUT REMINDERS',
      ]) {
        expect(sectionCards.add(sectionMaterial(title)), isTrue);
      }

      ChoiceChip experienceChip(String label) => tester.widget<ChoiceChip>(
        find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
      );
      final selected = experienceChip('Intermediate');
      final unselected = experienceChip('Beginner');
      expect(selected.selected, isTrue);
      expect(selected.selectedColor, const Color(0xFFC93000));
      expect(unselected.selected, isFalse);
      expect(unselected.backgroundColor, GymColors.light.heroEnd);
      expect(
        unselected.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(9)),
        ),
      );

      await _selectGoalsPreferencesView(tester, preferences: false);
      expect(find.text('EXPERIENCE LEVEL'), findsNothing);
      final goalsCard = sectionMaterial('MANUAL TRAINING GOALS');
      for (final preferenceCard in sectionCards) {
        expect(preferenceCard.color, goalsCard.color);
        expect(preferenceCard.shape, goalsCard.shape);
      }

      Finder goalSurface(String label, Color? fill) => find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color == fill,
        ),
      );
      expect(
        goalSurface(
          'No manual goals yet. Add a training goal to guide your plan.',
          unselected.backgroundColor,
        ),
        findsOneWidget,
      );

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
      expect(
        goalSurface('Bench 100 kg', selected.selectedColor),
        findsOneWidget,
      );
      final askCoach = find.byKey(const ValueKey('suggest-goal-button'));
      expect(
        find.descendant(of: askCoach, matching: find.text('ASK AI COACH')),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(askCoach).dy,
        greaterThan(tester.getBottomLeft(find.text('Bench 100 kg')).dy),
      );

      // Standalone Privacy & Access tile and tracking setting are completely removed.
      expect(
        find.byKey(const ValueKey('open-privacy-scene-tile')),
        findsNothing,
      );
      expect(find.text('PRIVACY & ACCESS'), findsNothing);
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

      await _selectGoalsPreferencesView(tester, preferences: false);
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

    await _selectGoalsPreferencesView(tester, preferences: false);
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

      // User A progresses through Goal -> Body/Sex -> Level -> Gym Story -> Age -> Equipment -> Styles -> Privacy -> Summary.
      await tester.pumpWidget(buildOnboardingFor('user-a'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-goal-strength')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-sex-male')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-level-advanced')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      final openEditor = find.byKey(
        const ValueKey('onboarding-story-open-editor'),
      );
      await tester.ensureVisible(openEditor);
      await tester.pumpAndSettle();
      await tester.tap(openEditor);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-gym-story')),
        'Two years of barbell strength training.',
      );
      await tester.tap(
        find.byKey(const ValueKey('onboarding-story-editor-done')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      // Age
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      // Equipment
      expect(find.text('AVAILABLE EQUIPMENT'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('onboarding-equip-full-gym')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      // Preferred Styles (skip) -> directly to Summary
      expect(find.text('PREFERRED STYLES'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      expect(find.text("YOU'RE ALL SET"), findsOneWidget);
      expect(find.text('Get stronger on main lifts'), findsOneWidget);

      // Simulate app termination (unmount entire tree).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      // Reopen as User A -> resumes directly on Summary with cached story, level & goal!
      await tester.pumpWidget(buildOnboardingFor('user-a'));
      await tester.pumpAndSettle();
      expect(find.text("YOU'RE ALL SET"), findsOneWidget);
      expect(find.text('Get stronger on main lifts'), findsOneWidget);
      expect(
        find.text('Two years of barbell strength training.'),
        findsOneWidget,
      );
      expect(find.text('Advanced'), findsOneWidget);

      // Go back one step -> lands on Preferred Styles (no privacy step).
      await tester.tap(find.byKey(const ValueKey('onboarding-back')));
      await tester.pumpAndSettle();
      expect(find.text('PREFERRED STYLES'), findsWidgets);

      // Reopen as User B -> isolated, starts cleanly on Step 1 (Goal)!
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(buildOnboardingFor('user-b'));
      await tester.pumpAndSettle();
      expect(find.text('CHOOSE YOUR MAIN GOAL'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'old saved onboarding drafts at former privacy (7) or summary (8) index resume at the new summary step',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final legacyIndex in const [7, 8]) {
        final storage = <String, String>{
          'onboarding_draft_legacy-$legacyIndex.json':
              '{"stepIndex":$legacyIndex,"goalType":"Strength","goalTitle":"Get stronger on main lifts","experienceLevel":"Intermediate","sex":"male","equipment":["full-gym"],"allowTracking":true,"allowFriendRequests":true,"allowWorkoutSharing":true}',
        };
        final draftStore = OnboardingDraftStore(
          readRaw: (k) async => storage[k],
          writeRaw: (k, v) async => storage[k] = v,
          deleteRaw: (k) async => storage.remove(k),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              onboardingDraftStoreProvider.overrideWithValue(draftStore),
              profileRepositoryProvider.overrideWithValue(
                FakeProfileRepository(),
              ),
              goalsPreferencesRepositoryProvider.overrideWithValue(
                FakeGoalsPreferencesRepository(),
              ),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: OnboardingScreen(
                key: ValueKey('legacy-$legacyIndex'),
                uid: 'legacy-$legacyIndex',
                initialProfile: const {},
                fallbackDisplayName: 'Selim',
                currentTheme: ThemeMode.dark,
                onThemePreview: (_) {},
                onComplete: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text("YOU'RE ALL SET"), findsOneWidget);
        expect(find.text('Get stronger on main lifts'), findsOneWidget);
        expect(find.text('Privacy & access'), findsNothing);
        expect(tester.takeException(), isNull);
      }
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
    'ProfileScreen displays gym story once, acknowledges it on backend, and hides on reload',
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
            body: ProfileScreen(
              themeMode: ThemeMode.dark,
              onThemeChanged: (_) {},
            ),
          ),
        ),
      );

      // First visit shows the gym story card and the dismissible Add a profile photo prompt.
      await tester.pumpWidget(buildProfile());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-hero-fallback')), findsOneWidget);
      expect(find.text('Selim Efe, 23'), findsOneWidget);
      expect(find.byKey(const Key('profile-avatar-button')), findsOneWidget);
      expect(find.byKey(const Key('profile-add-photo-prompt')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-dismiss-photo-prompt')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-add-photo-prompt')), findsNothing);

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
      fakeProfileRepo._profile['avatarData'] = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lXcAAAAASUVORK5CYII=';
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(buildProfile());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-hero-photo')), findsOneWidget);
      expect(find.byKey(const Key('profile-hero-fallback')), findsNothing);
      expect(find.text('Selim Efe, 23'), findsOneWidget);
      expect(find.byKey(const Key('profile-gym-story-card')), findsNothing);
      // Standalone Privacy & Access card is removed from Profile; Friends & Sharing remains.
      expect(find.byKey(const ValueKey('profile-open-privacy')), findsNothing);
      final friendsLink = find.byKey(const ValueKey('profile-open-friends'));
      await tester.scrollUntilVisible(
        friendsLink,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(friendsLink, findsOneWidget);
      expect(find.byKey(const ValueKey('profile-open-privacy')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfileScreen editing height and tapping SAVE PROFILE closes sheet cleanly without disposal assertion',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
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
              body: ProfileScreen(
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

      await tester.tap(find.byTooltip('Back to profile'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-profile-name')), findsNothing);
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

      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      await tester.pumpAndSettle();
      expect(find.text('6 ft 0 in'), findsOneWidget);
      expect(find.text('165 lb'), findsOneWidget);

      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();
      expect(find.text('Feet'), findsOneWidget);
      expect(find.text('Inches'), findsOneWidget);
      await tester.enterText(heightField, '6');
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-height-inches')),
        '0',
      );
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-weight')),
        '180',
      );
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      // The displayed 6 ft 0 in is a rounded rendering of the same height.
      expect(fakeProfileRepo.lastSavedProfile?['heightCm'], 182.0);
      expect(fakeProfileRepo.lastSavedProfile?['weightKg'], 81.65);
    },
  );

  test('formatWeightLoad formats metric and imperial loads cleanly', () {
    expect(formatWeightLoad(80.0, imperial: false), '80 kg');
    expect(formatWeightLoad(82.5, imperial: false), '82.5 kg');
    expect(formatWeightLoad(80.0, imperial: true), '176.4 lb');
    expect(formatWeightLoad(45.36, imperial: true), '100 lb');
  });

  testWidgets(
    'ProfileScreen omits trailing subtitle dot without createdAtUtc, uses unit preference for records, accepts blank imperial inches, and preserves reminder lead time',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeProfileRepo = FakeProfileRepository(
        initialProfile: {
          'firebaseUid': 'uid-1',
          'displayName': 'Selim Efe',
          'age': 23,
          'heightCm': 182.9,
          'weightKg': 75.0,
          'experienceLevel': 'Beginner',
          'primaryGoal': 'Upper body hypertrophy',
          'displayTimezone': 'Europe/Istanbul',
          'workoutRemindersEnabled': true,
          'defaultReminderLeadMinutes': 15,
          'onboardingCompleted': true,
        },
      );

      final progress = ProgressData(
        weeks: [ProgressWeek(1, 560, startDate: DateTime(2026, 5, 4))],
        muscles: const [],
        metrics: const [
          ExerciseMetric(
            'Barbell Bench Press',
            [70],
            exerciseId: 'barbell-bench-press',
            weeklyBestRepetitions: [8],
            bestLoadKg: 70,
            bestRepetitions: 8,
          ),
        ],
        history: [
          WorkoutHistory(DateTime.utc(2026, 5, 5, 10), const [
            WorkoutHistorySet('barbell-bench-press', 8, 70.0),
          ]),
          WorkoutHistory(DateTime.utc(2026, 4, 1, 10), const [
            WorkoutHistorySet('barbell-bench-press', 10, 80.0),
          ]),
        ],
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
              FakeProgressRepository(progress: progress),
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
              body: ProfileScreen(
                themeMode: ThemeMode.dark,
                onThemeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Subtitle omits trailing separator when createdAtUtc is missing.
      expect(find.text('Beginner'), findsOneWidget);
      expect(find.text('Beginner · '), findsNothing);

      // The exercise has a single summary row with its weight record.
      final benchPrKg = find.text('80 kg');
      await tester.scrollUntilVisible(
        benchPrKg,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(benchPrKg, findsOneWidget);
      expect(find.text('10 reps'), findsNothing);

      await tester.ensureVisible(benchPrKg);
      await tester.pumpAndSettle();
      await tester.tap(benchPrKg);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('progress-exercise-record-sheet')),
        findsOneWidget,
      );
      expect(find.text('ALL-TIME BEST LOAD'), findsOneWidget);
      final chart = find.byKey(const Key('progress-exercise-record-chart'));
      expect(chart, findsOneWidget);

      await tester.tap(find.byKey(const Key('progress-record-mode-reps')));
      await tester.pumpAndSettle();
      expect(find.text('ALL-TIME BEST REPS'), findsOneWidget);
      expect(find.text('10 reps'), findsWidgets);
      expect(chart, findsOneWidget);

      await tester.tap(find.byKey(const Key('progress-record-mode-load')));
      await tester.pumpAndSettle();
      expect(find.text('ALL-TIME BEST LOAD'), findsOneWidget);
      await tester.tap(find.byKey(const Key('progress-exercise-record-close')));
      await tester.pumpAndSettle();

      // Open Edit Profile, toggle to LB then cancel -> preference should not change.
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
      final lbToggle = find.text('LB');
      await tester.ensureVisible(lbToggle);
      await tester.tap(lbToggle);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to profile'));
      await tester.pumpAndSettle();
      expect(find.text('75 kg'), findsOneWidget);

      // Re-open Edit Profile, switch to FT/LB, leave Inches blank, toggle reminders off, and save.
      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();
      await tester.ensureVisible(lbToggle);
      await tester.tap(lbToggle);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-height')),
        '6',
      );
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-height-inches')),
        '',
      );
      await tester.pumpAndSettle();

      // Converting ft -> cm with blank inches defaults inches to 0 (182.9 cm).
      await tester.ensureVisible(find.text('KG'));
      await tester.tap(find.text('KG'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('edit-profile-height')),
            )
            .controller!
            .text,
        '182.9',
      );

      // Switch back to FT and leave inches blank for save validation.
      await tester.ensureVisible(lbToggle);
      await tester.tap(lbToggle);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-height')),
        '6',
      );
      await tester.enterText(
        find.byKey(const ValueKey('edit-profile-height-inches')),
        '',
      );
      await tester.pumpAndSettle();

      // Edit Profile only edits identity/body metrics (not goals or reminders).
      expect(find.text('Primary goal'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);

      final saveBtn = find.byKey(const ValueKey('edit-profile-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Blank inches saved cleanly as 6'0" (182.9 cm) without sending goal/reminder fields.
      expect(fakeProfileRepo.lastSavedProfile?['heightCm'], 182.9);
      expect(
        fakeProfileRepo.lastSavedProfile?['measurementUnitPreference'],
        'lb',
      );
      expect(
        fakeProfileRepo.lastSavedProfile?.containsKey('primaryGoal'),
        false,
      );
      expect(
        fakeProfileRepo.lastSavedProfile?.containsKey(
          'workoutRemindersEnabled',
        ),
        false,
      );

      // Profile displays imperial units (overriding tr_TR locale) and keeps existing reminder summary.
      expect(find.text('6 ft 0 in'), findsOneWidget);
      expect(find.text('165 lb'), findsOneWidget);
      expect(find.text('15 min before'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('176.4 lb'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('176.4 lb'), findsOneWidget);
      expect(find.text('10 reps'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EditProfileSheet shows SAVING… in flight and surfaces backend DioException error messages',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final completer = Completer<Map<String, dynamic>>();
      final fakeProfileRepo = FakeProfileRepository(
        initialProfile: {
          'firebaseUid': 'uid-1',
          'displayName': 'Selim Efe',
          'displayTimezone': 'UTC',
          'onboardingCompleted': true,
        },
      )..saveOverride = (_) => completer.future;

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
              body: ProfileScreen(
                themeMode: ThemeMode.dark,
                onThemeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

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

      final saveBtn = find.byKey(const ValueKey('edit-profile-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(find.text('SAVING…'), findsOneWidget);
      expect(find.text('SAVING?'), findsNothing);

      completer.completeError(
        DioException(
          requestOptions: RequestOptions(path: '/api/me'),
          response: Response(
            requestOptions: RequestOptions(path: '/api/me'),
            statusCode: 400,
            data: const {'error': 'Display timezone is invalid.'},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Display timezone is invalid.'), findsOneWidget);
      expect(find.text('SAVE PROFILE'), findsOneWidget);

      // Non-Dio error falls back to generic message.
      fakeProfileRepo.saveOverride = (_) async => throw StateError('boom');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Could not save profile. Try again.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Saving preferences preserves reminder changes and confirms on Profile',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeRepo = FakeGoalsPreferencesRepository()
        ..preferences = const UserPreferences(
          experienceLevel: 'Intermediate',
          availableEquipment: 'Full Gym',
          preferredTrainingStyles: 'Strength training',
          themePreference: 'dark',
          displayTimezone: 'Europe/Istanbul',
          workoutRemindersEnabled: true,
          defaultReminderLeadMinutes: 60,
          allowFriendRequests: false,
          allowWorkoutSharing: false,
        );

      final auth = FakeAuthRepository();
      await auth.signInWithEmail(
        email: 'ahmet@example.com',
        password: 'secret123',
      );
      await tester.pumpWidget(
        buildTestApp(repository: auth, goalsPreferencesRepository: fakeRepo),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dashboard-nav-Profile')));
      await tester.pumpAndSettle();

      final managePreferences = find.byKey(
        const ValueKey('profile-manage-goals-prefs'),
      );
      await tester.scrollUntilVisible(
        managePreferences,
        250,
        scrollable: find.descendant(
          of: find.byKey(const Key('profile-screen')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(managePreferences);
      await tester.pumpAndSettle();
      expect(find.byType(GoalsPreferencesScreen), findsOneWidget);

      final reminderSwitch = find.byKey(
        const ValueKey('prefs-reminders-switch'),
      );
      await tester.scrollUntilVisible(
        reminderSwitch,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(reminderSwitch);
      await tester.pumpAndSettle();
      await tester.tap(reminderSwitch);
      await tester.pumpAndSettle();

      await _selectGoalsPreferencesView(tester, preferences: false);
      expect(
        find.byKey(const ValueKey('add-goal-button')).hitTestable(),
        findsOneWidget,
      );
      await _selectGoalsPreferencesView(tester, preferences: true);

      final saveButton = find.byKey(const ValueKey('save-preferences-button'));
      await tester.scrollUntilVisible(
        saveButton,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(fakeRepo.preferenceUpdates, hasLength(1));
      expect(
        fakeRepo.preferenceUpdates.single.containsKey('displayTimezone'),
        isFalse,
      );
      expect(
        fakeRepo.preferenceUpdates.single['workoutRemindersEnabled'],
        false,
      );
      expect(
        fakeRepo.preferenceUpdates.single['defaultReminderLeadMinutes'],
        60,
      );
      expect(find.byType(GoalsPreferencesScreen), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
      final statusBanner = find.byKey(
        const ValueKey('profile-prefs-saved-banner'),
      );
      expect(statusBanner, findsOneWidget);
      expect(
        tester.widget<PreferencesStatusBanner>(statusBanner).isError,
        isFalse,
      );
      expect(find.text('Preferences saved.'), findsOneWidget);
      expect(tester.getTopLeft(statusBanner).dy, greaterThanOrEqualTo(0));
      expect(tester.getBottomLeft(statusBanner).dy, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GoalsPreferencesScreen and GoalEditorSheet surface backend DioException errors inline',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final failingRepo = _FailingGoalsPreferencesRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsPreferencesRepositoryProvider.overrideWithValue(failingRepo),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: const GoalsPreferencesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Goal editor surfaces backend DioException error.
      await _selectGoalsPreferencesView(tester, preferences: false);
      await tester.tap(find.byKey(const ValueKey('add-goal-button')));
      await tester.pumpAndSettle();
      final saveGoalBtn = find.byKey(const ValueKey('goal-save-button'));
      await tester.ensureVisible(saveGoalBtn);
      await tester.tap(saveGoalBtn);
      await tester.pumpAndSettle();
      expect(find.text('Goal title already exists.'), findsOneWidget);

      await tester.tap(find.byTooltip('Close goal editor'));
      await tester.pumpAndSettle();

      // 2. Preferences save surfaces backend DioException error right next to SAVE PREFERENCES.
      await _selectGoalsPreferencesView(tester, preferences: true);
      final savePrefsBtn = find.byKey(
        const ValueKey('save-preferences-button'),
      );
      await tester.scrollUntilVisible(
        savePrefsBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(savePrefsBtn);
      await tester.pumpAndSettle();
      await tester.tap(savePrefsBtn);
      await tester.pumpAndSettle();

      expect(find.text('Could not update workout reminders.'), findsOneWidget);
      final prefsBanner = find.byKey(const ValueKey('prefs-status-banner'));
      expect(tester.getTopLeft(prefsBanner).dy, greaterThanOrEqualTo(0));
      expect(tester.getBottomLeft(prefsBanner).dy, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sign-in and resume sync the device timezone automatically', (
    tester,
  ) async {
    const channel = MethodChannel('com.gymtracker.app/device_timezone');
    final messenger = tester.binding.defaultBinaryMessenger;
    var timezone = 'Europe/Istanbul';
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getTimeZone');
      return timezone;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final preferences = FakeGoalsPreferencesRepository();
    await tester.pumpWidget(
      buildTestApp(
        deviceTimezoneReader: readDeviceTimezone,
        goalsPreferencesRepository: preferences,
        profileRepository: FakeProfileRepository(
          initialProfile: const {
            'displayName': 'Athlete',
            'onboardingCompleted': true,
            'displayTimezone': 'UTC',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('entry-sign-in')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ahmet@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'secret123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(preferences.preferenceUpdates, [
      {'displayTimezone': 'Europe/Istanbul'},
    ]);

    timezone = 'America/New_York';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(preferences.preferenceUpdates, [
      {'displayTimezone': 'Europe/Istanbul'},
      {'displayTimezone': 'America/New_York'},
    ]);
  });
}

class _FailingGoalsPreferencesRepository
    extends FakeGoalsPreferencesRepository {
  @override
  Future<UserPreferences> updatePreferences(
    Map<String, Object?> payload,
  ) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/api/users/uid-1/preferences'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/users/uid-1/preferences'),
        statusCode: 400,
        data: const {'error': 'Could not update workout reminders.'},
      ),
    );
  }

  @override
  Future<UserGoal> createGoal({
    required GoalType goalType,
    required String title,
    String? targetMetric,
    String? targetDate,
    bool? isPrimary,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/api/users/uid-1/goals'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/users/uid-1/goals'),
        statusCode: 400,
        data: const {'error': 'Goal title already exists.'},
      ),
    );
  }
}
