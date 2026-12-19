import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/features/profile/data/goals_preferences_repository.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_options.dart';
import 'package:gymtracker/features/onboarding/domain/onboarding_state.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_controller.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/age_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/body_details_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/equipment_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/experience_level_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/goal_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/gym_story_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/summary_step_screen.dart';
import 'package:gymtracker/features/onboarding/presentation/screens/training_styles_step_screen.dart';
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

    test('applyDraft clamps legacy privacy/summary step indices and preserves imperial bounds', () {
      final initial = OnboardingState.fromInitialProfile(
        uid: 'u-2',
        initialProfile: const {},
        fallbackDisplayName: 'Alex',
        currentTheme: ThemeMode.dark,
        localeCountryCode: 'US',
      );

      final restored = initial.applyDraft({
        'stepIndex': 8,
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

      expect(restored.state.step, OnboardingStep.summary);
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
        'stepIndex': OnboardingStep.summary.index,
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
    test('handles unit toggles, 3-style cap, story prompts, and edit-from-summary round-trips', () async {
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

      // Step 0 -> 1
      expect(controller.state.canContinue, isFalse);
      controller.selectGoal('Strength');
      expect(controller.state.canContinue, isTrue);
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.body);

      // Height & weight unit conversions
      controller.selectHeightUnit('ft');
      expect(controller.state.heightUnit, 'ft');
      controller.selectWeightUnit('lb');
      expect(controller.state.weightUnit, 'lb');
      controller.selectSex('male');
      await controller.next(onComplete: (_) {});

      // Experience level
      controller.selectExperienceLevel('intermediate');
      await controller.next(onComplete: (_) {});

      // Gym story toggle add/remove
      expect(controller.toggleStoryPrompt('Sentence A.'), isTrue);
      expect(controller.state.gymStory, 'Sentence A.');
      expect(controller.toggleStoryPrompt('Sentence A.'), isFalse);
      expect(controller.state.gymStory, isEmpty);
      controller.setGymStory('Focused on barbell strength.');
      await controller.next(onComplete: (_) {});

      // Age -> Equipment -> Styles (max 3 cap) -> Summary
      controller.setAge(29);
      await controller.next(onComplete: (_) {});
      controller.toggleEquipment('full-gym');
      await controller.next(onComplete: (_) {});

      controller.toggleTrainingStyle('bodybuilding');
      controller.toggleTrainingStyle('strength');
      controller.toggleTrainingStyle('powerlifting');
      controller.toggleTrainingStyle('calisthenics'); // ignored over 3
      expect(controller.state.exercisePreferences, hasLength(3));
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.summary);

      // Edit-from-summary -> back returns directly to summary
      controller.beginEdit(OnboardingStep.age);
      expect(controller.state.step, OnboardingStep.age);
      expect(controller.state.isAtEditComplete, isTrue);
      controller.back();
      expect(controller.state.step, OnboardingStep.summary);
      expect(controller.state.isEditing, isFalse);

      // Edit-from-summary -> next saves and returns directly to summary
      controller.beginEdit(OnboardingStep.goal);
      controller.selectGoal('Hypertrophy');
      await controller.next(onComplete: (_) {});
      expect(controller.state.step, OnboardingStep.summary);
      expect(controller.state.goalType, 'Hypertrophy');

      // Theme toggle & reminder lead
      controller.setReminderLead(15);
      controller.toggleThemeFromTopBar();
      expect(previewedTheme, ThemeMode.light);

      // Submit completes and clears draft
      Map<String, dynamic>? completed;
      await controller.next(onComplete: (profile) => completed = profile);
      expect(completed?['onboardingCompleted'], isTrue);
      expect(profileRepo.lastPayload?['primaryGoalType'], 'Hypertrophy');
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
              stepIndex: OnboardingStep.summary.index,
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
      String? pickedGoal;
      await tester.pumpWidget(
        wrap(
          GoalStepScreen(
            firstName: 'Efe',
            selectedGoalType: '',
            scale: 1.0,
            onSelectGoal: (v) => pickedGoal = v,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-goal-strength')));
      expect(pickedGoal, 'Strength');

      String? pickedSex;
      await tester.pumpWidget(
        wrap(
          BodyDetailsStepScreen(
            sex: '',
            heightUnit: 'cm',
            heightCm: 175,
            heightFeet: 5,
            heightInches: 9,
            totalHeightInches: 69,
            weightUnit: 'kg',
            bodyWeight: 75,
            weightMin: 35,
            weightMax: 250,
            scale: 1.0,
            onSelectSex: (v) => pickedSex = v,
            onSelectHeightUnit: (_) {},
            onHeightCmChanged: (_) {},
            onHeightCmStep: (_) {},
            onImperialInchesChanged: (_) {},
            onImperialInchesStep: (_) {},
            onSelectWeightUnit: (_) {},
            onBodyWeightChanged: (_) {},
            onBodyWeightStep: (_) {},
            onMeasurementChangeEnd: () {},
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-sex-male')));
      expect(pickedSex, 'male');

      String? pickedLevel;
      await tester.pumpWidget(
        wrap(
          ExperienceLevelStepScreen(
            selectedLevel: '',
            scale: 1.0,
            onSelectLevel: (v) => pickedLevel = v,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-level-beginner')));
      expect(pickedLevel, 'beginner');

      var editorOpened = false;
      await tester.pumpWidget(
        wrap(
          GymStoryStepScreen(
            firstName: 'Efe',
            story: '',
            scale: 1.0,
            onPromptSelected: (_) {},
            onOpenEditor: () => editorOpened = true,
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('onboarding-story-open-editor')),
      );
      expect(editorOpened, isTrue);

      await tester.pumpWidget(
        wrap(AgeStepScreen(age: 25, scale: 1.0, onAgeChanged: (_) {})),
      );
      expect(find.text('25'), findsOneWidget);

      String? toggledEquip;
      await tester.pumpWidget(
        wrap(
          EquipmentStepScreen(
            selectedEquipment: const {},
            scale: 1.0,
            onToggleEquipment: (v) => toggledEquip = v,
          ),
        ),
      );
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
      expect(editedStep, OnboardingStep.age);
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
