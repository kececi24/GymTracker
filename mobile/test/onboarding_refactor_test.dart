import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_options.dart';
import 'package:gymtracker/features/onboarding/domain/onboarding_state.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_controller.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/age_and_sex_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/goal_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/gym_story_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/height_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/setup_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/summary_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/training_styles_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/weight_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/welcome_step_screen.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/profile/data/profile_repository.dart';

class _StubProfileRepository extends ProfileRepository {
  _StubProfileRepository({this.errorToThrow}) : super(Dio());

  Object? errorToThrow;
  Map<String, Object?>? lastPayload;

  @override
  Future<Map<String, dynamic>> completeOnboarding(
    Map<String, Object?> onboarding,
  ) async {
    if (errorToThrow != null) throw errorToThrow!;
    lastPayload = Map<String, Object?>.from(onboarding);
    return {...onboarding, 'onboardingCompleted': true};
  }
}

class _StubGoalsRepository extends GoalsPreferencesRepository {
  _StubGoalsRepository() : super(Dio());

  final List<String?> reviewedStories = [];

  @override
  Future<void> reviewGymStory({String? gymStory}) async {
    reviewedStories.add(gymStory);
  }
}

OnboardingDraftStore _memoryDraftStore(Map<String, String> storage) =>
    OnboardingDraftStore(
      readRaw: (key) async => storage[key],
      writeRaw: (key, value) async => storage[key] = value,
      deleteRaw: (key) async => storage.remove(key),
    );

void main() {
  group('OnboardingState domain logic', () {
    test(
      'initializes metric defaults for non-imperial locales and clamps bounds',
      () {
        final state = OnboardingState.fromInitialProfile(
          uid: 'u-1',
          initialProfile: const {
            'displayName': 'Ada Lovelace',
            'age': 10,
            'heightCm': 300,
            'weightKg': 20,
            'primaryGoal': 'Hypertrophy',
            'defaultReminderLeadMinutes': 0,
          },
          fallbackDisplayName: 'Fallback',
          currentTheme: ThemeMode.light,
          localeCountryCode: 'TR',
        );

        expect(state.step, OnboardingStep.welcome);
        expect(state.displayName, 'Ada Lovelace');
        expect(state.firstName, 'Ada');
        expect(state.initials, 'AL');
        expect(state.age, 16);
        expect(state.heightUnit, 'cm');
        expect(state.heightCm, 230);
        expect(state.weightUnit, 'kg');
        expect(state.bodyWeight, 35);
        expect(state.goalType, 'Hypertrophy');
        expect(state.remindersEnabled, isFalse);
        expect(state.themePreference, ThemeMode.light);
      },
    );

    test('applyDraft clamps legacy higher step indices and preserves imperial bounds', () {
      final initial = OnboardingState.fromInitialProfile(
        uid: 'u-2',
        initialProfile: const {},
        fallbackDisplayName: 'Alex',
        currentTheme: ThemeMode.dark,
        localeCountryCode: 'US',
      );

      final restored = initial.applyDraft({
        'stepIndex': 99,
        'goalType': 'FatLoss',
        'sex': 'female',
        'experienceLevel': 'advanced',
        'heightUnit': 'ft',
        'heightFeet': 9,
        'heightInches': 11,
        'weightUnit': 'lb',
        'bodyWeight': 999,
        'equipment': ['full-gym', 'dumbbells'],
        'themePreference': 'light',
      });

      expect(restored.state.step, OnboardingStep.gymStory);
      expect(restored.state.goalType, 'FatLoss');
      expect(restored.state.sex, 'female');
      expect(restored.state.experienceLevel, 'advanced');
      expect(restored.state.totalHeightInches, 90);
      expect(restored.state.heightFeet, 7);
      expect(restored.state.heightInches, 6);
      expect(restored.state.bodyWeight, 550);
      expect(restored.state.equipment, {'full-gym', 'dumbbells'});
      expect(restored.restoredTheme, ThemeMode.light);
    });

    test('applyDraft sanitizes unknown/corrupt equipment, style, and goal IDs and enforces max 3 styles', () {
      final initial = OnboardingState.fromInitialProfile(
        uid: 'u-corrupt',
        initialProfile: const {},
        fallbackDisplayName: 'Alex',
        currentTheme: ThemeMode.dark,
        localeCountryCode: 'TR',
      );

      final restored = initial.applyDraft({
        'stepIndex': OnboardingStep.gymStory.index,
        'goalType': 'RemovedLegacyGoal',
        'equipment': ['full-gym', 'deleted-kettlebell', 42, 'dumbbells'],
        'exercisePreferences': [
          'unknown-style',
          'bodybuilding',
          'strength',
          'powerlifting',
          'cardio',
        ],
      });

      expect(restored.state.goalType, isEmpty);
      expect(restored.state.equipment, {'full-gym', 'dumbbells'});
      expect(restored.state.exercisePreferences, {
        'bodybuilding',
        'strength',
        'powerlifting',
      });
    });
  });

  group('OnboardingController transitions & submission', () {
    test('handles new step order, unit toggles, combined setup validation, 3-style cap, inline prompts, and submit', () async {
      final storage = <String, String>{};
      ThemeMode? previewedTheme;
      final profileRepo = _StubProfileRepository();
      final goalsRepo = _StubGoalsRepository();

      final controller = OnboardingController(
        initialState: OnboardingState.fromInitialProfile(
          uid: 'user-ctrl',
          initialProfile: const {'displayName': 'Can'},
          fallbackDisplayName: 'Can',
          currentTheme: ThemeMode.dark,
          localeCountryCode: 'TR',
        ),
        draftStore: _memoryDraftStore(storage),
        profileRepository: profileRepo,
        goalsPreferencesRepository: goalsRepo,
        onThemePreview: (mode) => previewedTheme = mode,
        useFrameNavigationLock: false,
      );
      addTearDown(controller.dispose);

      // Step 0: Welcome -> Step 1: Age & Sex
      expect(controller.state.step, OnboardingStep.welcome);
      expect(controller.state.canContinue, isTrue);
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.ageAndSex);
      expect(controller.navigationDirection, 1);

      // Step 1: Age & Sex requires sex
      expect(controller.state.canContinue, isFalse);
      controller.setAge(29);
      controller.selectSex('male');
      expect(controller.state.canContinue, isTrue);
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.goal);

      // Step 2: Goal requires goalType
      expect(controller.state.canContinue, isFalse);
      controller.selectGoal('Strength');
      expect(controller.state.canContinue, isTrue);
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.height);

      // Step 3: Height unit toggle & advance -> Weight
      controller.selectHeightUnit('ft');
      expect(controller.state.heightUnit, 'ft');
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.weight);

      // Step 4: Weight unit toggle & advance -> Setup
      controller.selectWeightUnit('lb');
      expect(controller.state.weightUnit, 'lb');
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.setup);

      // Step 5: Combined Setup requires both experience level and equipment
      expect(controller.state.canContinue, isFalse);
      controller.selectExperienceLevel('intermediate');
      expect(controller.state.canContinue, isFalse);
      controller.toggleEquipment('full-gym');
      expect(controller.state.canContinue, isTrue);
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.trainingStyles);

      // Step 6: Training Styles (max 3 cap)
      controller.toggleTrainingStyle('bodybuilding');
      controller.toggleTrainingStyle('strength');
      controller.toggleTrainingStyle('powerlifting');
      controller.toggleTrainingStyle('calisthenics'); // ignored over 3
      expect(controller.state.exercisePreferences, hasLength(3));
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.gymStory);

      // Back updates direction to -1 and returns to Training Styles
      controller.back();
      expect(controller.navigationDirection, -1);
      expect(controller.state.step, OnboardingStep.trainingStyles);

      // Skip optional Training Styles -> Gym Story
      await controller.skipStep(onComplete: (_) {});
      expect(controller.navigationDirection, 1);
      expect(controller.state.step, OnboardingStep.gymStory);

      // Step 7: Inline gym story prompt toggle + submit
      expect(controller.toggleStoryPrompt('Sentence A.'), isTrue);
      expect(controller.state.gymStory, 'Sentence A.');
      expect(controller.toggleStoryPrompt('Sentence A.'), isFalse);
      expect(controller.state.gymStory, isEmpty);
      controller.setGymStory('Focused on barbell strength.');

      controller.setReminderLead(15);
      controller.toggleThemeFromTopBar();
      expect(previewedTheme, ThemeMode.light);

      Map<String, dynamic>? completed;
      await controller.next(onComplete: (profile) => completed = profile);
      expect(completed?['onboardingCompleted'], isTrue);
      expect(profileRepo.lastPayload?['primaryGoalType'], 'Strength');
      expect(profileRepo.lastPayload?['age'], 29);
      expect(profileRepo.lastPayload?['defaultReminderLeadMinutes'], 15);
      expect(goalsRepo.reviewedStories, ['Focused on barbell strength.']);
      expect(storage, isEmpty);
    });

    test('surfaces formatted DioException error and allows retry', () async {
      final profileRepo = _StubProfileRepository(
        errorToThrow: DioException(
          requestOptions: RequestOptions(
            baseUrl: 'https://api.example.com',
            path: '/onboarding',
          ),
          response: Response(
            requestOptions: RequestOptions(path: '/onboarding'),
            statusCode: 400,
            data: const {'error': 'Age must be at least 16.'},
          ),
        ),
      );
      final controller = OnboardingController(
        initialState:
            OnboardingState.fromInitialProfile(
              uid: 'user-err',
              initialProfile: const {'displayName': 'Can'},
              fallbackDisplayName: 'Can',
              currentTheme: ThemeMode.dark,
              localeCountryCode: 'TR',
            ).copyWith(
              stepIndex: OnboardingStep.gymStory.index,
              goalType: 'Strength',
              sex: 'male',
              experienceLevel: 'beginner',
              equipment: const {'full-gym'},
            ),
        draftStore: _memoryDraftStore({}),
        profileRepository: profileRepo,
        goalsPreferencesRepository: _StubGoalsRepository(),
        onThemePreview: (_) {},
        useFrameNavigationLock: false,
      );
      addTearDown(controller.dispose);

      await controller.next(onComplete: (_) {});
      expect(controller.state.saving, isFalse);
      expect(controller.state.error, 'Age must be at least 16.');

      profileRepo.errorToThrow = null;
      Map<String, dynamic>? completed;
      await controller.next(onComplete: (profile) => completed = profile);
      expect(controller.state.error, isNull);
      expect(completed?['onboardingCompleted'], isTrue);
    });
  });

  group('Isolated onboarding step screens', () {
    Widget wrap(Widget child) => MaterialApp(
      theme: buildGymTheme(Brightness.dark),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

    testWidgets('each step screen renders independently and fires callbacks', (
      tester,
    ) async {
      var started = false;
      var skipped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildGymTheme(Brightness.dark),
          home: Scaffold(
            body: WelcomeStepScreen(
              firstName: 'Efe',
              themePreference: ThemeMode.dark,
              scale: 1.0,
              onStart: () => started = true,
              onToggleTheme: () {},
              onSkipToApp: () => skipped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-welcome-start')));
      expect(started, isTrue);
      await tester.tap(find.byKey(const ValueKey('onboarding-welcome-skip')));
      expect(skipped, isTrue);

      String? pickedSex;
      await tester.pumpWidget(
        wrap(
          AgeAndSexStepScreen(
            age: 25,
            sex: '',
            scale: 1.0,
            onAgeChanged: (_) {},
            onSelectSex: (v) => pickedSex = v,
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('onboarding-age-wheel')),
        findsOneWidget,
      );
      expect(find.text('Man'), findsOneWidget);
      expect(find.text('Woman'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-sex-male')));
      expect(pickedSex, 'male');

      String? pickedGoal;
      await tester.pumpWidget(
        wrap(
          GoalStepScreen(
            selectedGoalType: '',
            scale: 1.0,
            onSelectGoal: (v) => pickedGoal = v,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-goal-strength')));
      expect(pickedGoal, 'Strength');

      int? steppedHeight;
      await tester.pumpWidget(
        wrap(
          HeightStepScreen(
            heightUnit: 'cm',
            heightCm: 175,
            heightFeet: 5,
            heightInches: 9,
            totalHeightInches: 69,
            scale: 1.0,
            onSelectHeightUnit: (_) {},
            onHeightCmChanged: (_) {},
            onHeightCmStep: (v) => steppedHeight = v,
            onImperialInchesChanged: (_) {},
            onImperialInchesStep: (_) {},
            onMeasurementChangeEnd: () {},
          ),
        ),
      );
      await tester.tap(find.byTooltip('Increase cm'));
      expect(steppedHeight, 176);

      int? steppedWeight;
      await tester.pumpWidget(
        wrap(
          WeightStepScreen(
            weightUnit: 'kg',
            bodyWeight: 75,
            weightMin: 35,
            weightMax: 250,
            scale: 1.0,
            onSelectWeightUnit: (_) {},
            onBodyWeightChanged: (_) {},
            onBodyWeightStep: (v) => steppedWeight = v,
            onMeasurementChangeEnd: () {},
          ),
        ),
      );
      await tester.tap(find.byTooltip('Decrease kg'));
      expect(steppedWeight, 74);

      String? pickedLevel;
      String? toggledEquip;
      await tester.pumpWidget(
        wrap(
          SetupStepScreen(
            selectedLevel: '',
            selectedEquipment: const {},
            scale: 1.0,
            onSelectLevel: (v) => pickedLevel = v,
            onToggleEquipment: (v) => toggledEquip = v,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-level-beginner')));
      expect(pickedLevel, 'beginner');
      await tester.tap(find.byKey(const ValueKey('onboarding-equip-full-gym')));
      expect(toggledEquip, 'full-gym');

      String? toggledStyle;
      await tester.pumpWidget(
        wrap(
          TrainingStylesStepScreen(
            selectedStyles: const {},
            scale: 1.0,
            onToggleStyle: (v) => toggledStyle = v,
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('onboarding-style-bodybuilding')),
      );
      expect(toggledStyle, 'bodybuilding');

      String? tappedPrompt;
      String? typedStory;
      await tester.pumpWidget(
        wrap(
          GymStoryStepScreen(
            story: '',
            scale: 1.0,
            onPromptSelected: (v) => tappedPrompt = v,
            onStoryChanged: (v) => typedStory = v,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-story-chip-0')));
      expect(tappedPrompt, gymStoryPromptChips[0].$2);
      await tester.enterText(
        find.byKey(const ValueKey('onboarding-gym-story')),
        'Training 3 days a week.',
      );
      expect(typedStory, 'Training 3 days a week.');

      OnboardingStep? editedStep;
      final summaryState =
          OnboardingState.fromInitialProfile(
            uid: 'u',
            initialProfile: const {'displayName': 'Efe'},
            fallbackDisplayName: 'Efe',
            currentTheme: ThemeMode.dark,
            localeCountryCode: 'TR',
          ).copyWith(
            goalType: 'Strength',
            sex: 'male',
            experienceLevel: 'intermediate',
            equipment: const {'full-gym'},
          );
      await tester.pumpWidget(
        wrap(
          SummaryStepScreen(
            state: summaryState,
            scale: 1.0,
            onBeginEdit: (step) => editedStep = step,
            onSelectReminderLead: (_) {},
            onSelectTheme: (_) {},
          ),
        ),
      );
      expect(find.text("YOU'RE ALL SET"), findsOneWidget);
      await tester.tap(find.text('AGE'));
      expect(editedStep, OnboardingStep.ageAndSex);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'SummaryStepScreen ignores unrecognized equipment and style IDs without throwing',
      (tester) async {
        final corruptState =
            OnboardingState.fromInitialProfile(
              uid: 'u-summary-corrupt',
              initialProfile: const {'displayName': 'Efe'},
              fallbackDisplayName: 'Efe',
              currentTheme: ThemeMode.dark,
              localeCountryCode: 'TR',
            ).copyWith(
              goalType: 'Strength',
              sex: 'male',
              experienceLevel: 'intermediate',
              equipment: const {'full-gym', 'stale-equipment-id'},
              exercisePreferences: const {'stale-style-id'},
            );

        await tester.pumpWidget(
          wrap(
            SummaryStepScreen(
              state: corruptState,
              scale: 1.0,
              onBeginEdit: (_) {},
              onSelectReminderLead: (_) {},
              onSelectTheme: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);
        expect(find.text('Full gym'), findsOneWidget);
        expect(find.text('Skipped'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
