import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';
import 'package:gymtracker/core/theme/gym_palette_provider.dart';
import 'package:gymtracker/shared/rive/gimo_mascot_view.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_draft_store.dart';
import 'package:gymtracker/features/onboarding/data/onboarding_options.dart';
import 'package:gymtracker/features/onboarding/domain/onboarding_state.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_controller.dart';
import 'package:gymtracker/features/onboarding/presentation/onboarding_screen.dart';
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
  _StubProfileRepository({this.errorToThrow, this.pendingGate}) : super(Dio());

  Object? errorToThrow;
  Completer<void>? pendingGate;
  Map<String, Object?>? lastPayload;

  @override
  Future<Map<String, dynamic>> completeOnboarding(
    Map<String, Object?> onboarding,
  ) async {
    if (pendingGate != null) {
      await pendingGate!.future;
    }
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
  testWidgets(
    'restored and tapped goals update the live palette and mascot without submitting',
    (tester) async {
      final storage = <String, String>{
        'onboarding_draft_palette.json':
            '{"draftVersion":2,"stepIndex":${OnboardingStep.goal.index},"goalType":"Strength"}',
      };
      final profile = _StubProfileRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            onboardingDraftStoreProvider.overrideWithValue(
              _memoryDraftStore(storage),
            ),
            profileRepositoryProvider.overrideWithValue(profile),
            goalsPreferencesRepositoryProvider.overrideWithValue(
              _StubGoalsRepository(),
            ),
          ],
          child: MaterialApp(
            theme: buildGymTheme(Brightness.dark),
            home: OnboardingScreen(
              uid: 'palette',
              initialProfile: const {},
              fallbackDisplayName: 'A',
              currentTheme: ThemeMode.dark,
              onThemePreview: (_) {},
              onComplete: (_) => fail('goal tap must not submit'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(OnboardingScreen)),
        listen: false,
      );
      expect(scope.read(gymPaletteProvider), GymViaPalette.championshipGold);
      final chip = find.byKey(const ValueKey('onboarding-goal-fatloss'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(scope.read(gymPaletteProvider), GymViaPalette.coralFlame);
      final mascot = tester.widget<GimoMascotView>(
        find.byKey(const Key('onboarding-goal-gimo')),
      );
      expect(mascot.pose, GimoPose.flex);
      expect(mascot.flexSignal, 1);
      expect(profile.lastPayload, isNull);
    },
  );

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

    test('applyDraft migrates unversioned legacy step 4 (Age) to ageAndSex while preserving saved answers', () {
      final initial = OnboardingState.fromInitialProfile(
        uid: 'u-legacy-age',
        initialProfile: const {},
        fallbackDisplayName: 'Alex',
        currentTheme: ThemeMode.dark,
        localeCountryCode: 'TR',
      );

      // Legacy main order: step 4 was Age (not yet confirmed).
      final restored = initial.applyDraft({
        'stepIndex': 4,
        'goalType': 'Hypertrophy',
        'sex': 'female',
        'experienceLevel': 'intermediate',
        'heightCm': 168,
        'bodyWeight': 62,
        'gymStory': 'Returning after a break.',
      });

      expect(restored.state.step, OnboardingStep.ageAndSex);
      expect(restored.state.goalType, 'Hypertrophy');
      expect(restored.state.sex, 'female');
      expect(restored.state.experienceLevel, 'intermediate');
      expect(restored.state.heightCm, 168);
      expect(restored.state.bodyWeight, 62);
      expect(restored.state.gymStory, 'Returning after a break.');
    });

    test('applyDraft maps unversioned legacy step 5 (Equipment) to setup and respects draftVersion 2 step indices', () {
      final initial = OnboardingState.fromInitialProfile(
        uid: 'u-legacy-equip',
        initialProfile: const {},
        fallbackDisplayName: 'Alex',
        currentTheme: ThemeMode.dark,
        localeCountryCode: 'TR',
      );

      final legacyEquip = initial.applyDraft({
        'stepIndex': 5,
        'goalType': 'Strength',
        'sex': 'male',
        'experienceLevel': 'beginner',
        'age': 31,
      });
      expect(legacyEquip.state.step, OnboardingStep.setup);
      expect(legacyEquip.state.age, 31);

      final legacyMissingSex = initial.applyDraft({
        'stepIndex': 5,
        'goalType': 'Strength',
        'experienceLevel': 'beginner',
      });
      expect(legacyMissingSex.state.step, OnboardingStep.ageAndSex);

      final v2Draft = initial.applyDraft({
        'draftVersion': OnboardingState.currentDraftVersion,
        'stepIndex': OnboardingStep.weight.index,
        'goalType': 'Strength',
        'sex': 'male',
        'age': 31,
      });
      expect(v2Draft.state.step, OnboardingStep.weight);
      expect(v2Draft.state.toDraftJson()['draftVersion'], 2);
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

    test('skipStep on gymStory omits typed and restored story from outgoing payload and skips AI review', () async {
      // 1. Typed story then Skip
      final typedProfileRepo = _StubProfileRepository();
      final typedGoalsRepo = _StubGoalsRepository();
      final typedCtrl = OnboardingController(
        initialState:
            OnboardingState.fromInitialProfile(
              uid: 'u-skip-typed',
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
        profileRepository: typedProfileRepo,
        goalsPreferencesRepository: typedGoalsRepo,
        onThemePreview: (_) {},
        useFrameNavigationLock: false,
      );
      addTearDown(typedCtrl.dispose);

      typedCtrl.setGymStory('Typed story that user decided to skip.');
      Map<String, dynamic>? typedCompleted;
      await typedCtrl.skipStep(
        onComplete: (profile) => typedCompleted = profile,
      );

      expect(typedCompleted?['onboardingCompleted'], isTrue);
      expect(typedProfileRepo.lastPayload, isNotNull);
      expect(typedProfileRepo.lastPayload!.containsKey('gymStory'), isFalse);
      expect(typedGoalsRepo.reviewedStories, isEmpty);

      // 2. Restored nonempty draft then Skip
      final storage = <String, String>{
        'onboarding_draft_u-skip-draft.json':
            '{"draftVersion":2,"stepIndex":${OnboardingStep.gymStory.index},"goalType":"Hypertrophy","sex":"female","experienceLevel":"intermediate","equipment":["dumbbells"],"gymStory":"Restored draft story that must not be sent."}',
      };
      final draftProfileRepo = _StubProfileRepository();
      final draftGoalsRepo = _StubGoalsRepository();
      final draftCtrl = OnboardingController(
        initialState: OnboardingState.fromInitialProfile(
          uid: 'u-skip-draft',
          initialProfile: const {'displayName': 'Ada'},
          fallbackDisplayName: 'Ada',
          currentTheme: ThemeMode.dark,
          localeCountryCode: 'TR',
        ),
        draftStore: _memoryDraftStore(storage),
        profileRepository: draftProfileRepo,
        goalsPreferencesRepository: draftGoalsRepo,
        onThemePreview: (_) {},
        useFrameNavigationLock: false,
      );
      addTearDown(draftCtrl.dispose);

      await draftCtrl.restoreDraft();
      expect(draftCtrl.state.step, OnboardingStep.gymStory);
      expect(
        draftCtrl.state.gymStory,
        'Restored draft story that must not be sent.',
      );

      Map<String, dynamic>? draftCompleted;
      await draftCtrl.skipStep(
        onComplete: (profile) => draftCompleted = profile,
      );

      expect(draftCompleted?['onboardingCompleted'], isTrue);
      expect(draftProfileRepo.lastPayload, isNotNull);
      expect(draftProfileRepo.lastPayload!.containsKey('gymStory'), isFalse);
      expect(draftGoalsRepo.reviewedStories, isEmpty);
      expect(storage, isEmpty);
    });

    testWidgets(
      'in-flight submission freezes story snapshot and disables editor and prompt chips',
      (tester) async {
        final gate = Completer<void>();
        final profileRepo = _StubProfileRepository(pendingGate: gate);
        final goalsRepo = _StubGoalsRepository();
        final storage = <String, String>{
          'onboarding_draft_u-inflight.json':
              '{"draftVersion":2,"stepIndex":${OnboardingStep.gymStory.index},"goalType":"Strength","sex":"male","experienceLevel":"intermediate","equipment":["full-gym"],"gymStory":"Story A"}',
        };

        Map<String, dynamic>? completed;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              onboardingDraftStoreProvider.overrideWithValue(
                _memoryDraftStore(storage),
              ),
              profileRepositoryProvider.overrideWithValue(profileRepo),
              goalsPreferencesRepositoryProvider.overrideWithValue(goalsRepo),
            ],
            child: MaterialApp(
              theme: buildGymTheme(Brightness.dark),
              home: OnboardingScreen(
                uid: 'u-inflight',
                initialProfile: const {'displayName': 'Can'},
                fallbackDisplayName: 'Can',
                currentTheme: ThemeMode.dark,
                onThemePreview: (_) {},
                onComplete: (p) => completed = p,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('onboarding-plan-ready')), findsOneWidget);
        final storyFieldFinder = find.byKey(
          const ValueKey('onboarding-gym-story'),
        );
        expect(tester.widget<TextField>(storyFieldFinder).enabled, isTrue);

        // Tap Save & finish while backend call stays pending.
        await tester.tap(find.byKey(const ValueKey('onboarding-finish')));
        await tester.pump();

        // Editor and chips must be disabled during pending submission.
        expect(tester.widget<TextField>(storyFieldFinder).enabled, isFalse);
        await tester.tap(
          find.byKey(const ValueKey('onboarding-story-chip-0')),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(
          tester.widget<TextField>(storyFieldFinder).controller!.text,
          'Story A',
        );

        gate.complete();
        await tester.pumpAndSettle();

        expect(completed?['onboardingCompleted'], isTrue);
        expect(profileRepo.lastPayload?['gymStory'], 'Story A');
        expect(goalsRepo.reviewedStories, ['Story A']);
      },
    );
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
