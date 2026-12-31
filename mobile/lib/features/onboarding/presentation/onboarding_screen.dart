import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/device_timezone.dart';
import '../../../core/theme/gym_palette_provider.dart';
import '../../../core/theme/gym_theme.dart';
import '../../../shared/rive/gimo_mascot_view.dart';
import '../../../shared/widgets/gymvia/coaching_preferences.dart';
import '../../../shared/widgets/gymvia/gymvia_card.dart';
import '../../profile/data/goals_preferences_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../data/onboarding_draft_store.dart';
import '../data/onboarding_options.dart';
import '../domain/onboarding_state.dart';
import 'onboarding_controller.dart';
import 'screens/age_and_sex_step_screen.dart';
import 'screens/goal_step_screen.dart';
import 'screens/gym_story_step_screen.dart';
import 'screens/height_step_screen.dart';
import 'screens/setup_step_screen.dart';
// import 'screens/summary_step_screen.dart'; // Commented out for now per redesign plan.
import 'screens/training_styles_step_screen.dart';
import 'screens/weight_step_screen.dart';
import 'screens/welcome_step_screen.dart';
import 'theme/onboarding_palette.dart';
import 'widgets/onboarding_footer.dart';
import 'widgets/onboarding_top_bar.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    required this.initialProfile,
    required this.fallbackDisplayName,
    required this.currentTheme,
    required this.onThemePreview,
    required this.onComplete,
    this.onSkip,
    this.uid = '',
    super.key,
  });

  final String uid;
  final Map<String, dynamic> initialProfile;
  final String fallbackDisplayName;
  final ThemeMode currentTheme;
  final ValueChanged<ThemeMode> onThemePreview;
  final ValueChanged<Map<String, dynamic>> onComplete;

  /// Optional callback allowing the user to bypass onboarding for the current
  /// session directly from the Welcome screen.
  final VoidCallback? onSkip;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  late final OnboardingController _controller;
  int _flex = 0;

  GymViaPalette _goalPalette(String goal) => switch (goal) {
    'FatLoss' => GymViaPalette.coralFlame,
    'Strength' => GymViaPalette.championshipGold,
    'Endurance' || 'OverallFitness' => GymViaPalette.skyCyan,
    _ => GymViaPalette.electricMint,
  };

  void _chooseGoal(String goal) {
    _controller.selectGoal(goal);
    ref.read(gymPaletteProvider.notifier).setPalette(_goalPalette(goal));
    setState(() => _flex++);
  }

  Future<void> _restorePaletteAndDraft() async {
    await _controller.restoreDraft();
    if (!mounted || _flex != 0 || _controller.state.goalType.isEmpty) return;
    ref
        .read(gymPaletteProvider.notifier)
        .setPalette(_goalPalette(_controller.state.goalType));
  }

  @override
  void initState() {
    super.initState();
    final countryCode =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    final initialState = OnboardingState.fromInitialProfile(
      uid: widget.uid,
      initialProfile: widget.initialProfile,
      fallbackDisplayName: widget.fallbackDisplayName,
      currentTheme: widget.currentTheme,
      localeCountryCode: countryCode,
    );
    _controller = OnboardingController(
      initialState: initialState,
      draftStore: ref.read(onboardingDraftStoreProvider),
      profileRepository: ref.read(profileRepositoryProvider),
      goalsPreferencesRepository: ref.read(goalsPreferencesRepositoryProvider),
      readDeviceTimezone: ref.read(deviceTimezoneReaderProvider),
      onThemePreview: (mode) {
        if (mounted) widget.onThemePreview(mode);
      },
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restorePaletteAndDraft());
    unawaited(_controller.syncDeviceTimezone());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_controller.persistDraft());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _handlePrimaryPressed() {
    unawaited(
      _controller.next(
        onComplete: (finalProfile) {
          if (mounted) widget.onComplete(finalProfile);
        },
      ),
    );
  }

  void _handleSkipStepPressed() {
    unawaited(
      _controller.skipStep(
        onComplete: (finalProfile) {
          if (mounted) widget.onComplete(finalProfile);
        },
      ),
    );
  }

  Widget _buildSetupStepScreen(
    OnboardingState state,
    double s,
  ) => switch (state.step) {
    OnboardingStep.welcome => const SizedBox.shrink(),
    OnboardingStep.ageAndSex => AgeAndSexStepScreen(
      age: state.age,
      sex: state.sex,
      scale: s,
      onAgeChanged: _controller.setAge,
      onSelectSex: _controller.selectSex,
    ),
    OnboardingStep.goal => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GimoMascotView(
          key: const Key('onboarding-goal-gimo'),
          size: 58,
          pose: state.goalType.isEmpty ? GimoPose.wave : GimoPose.flex,
          flexSignal: _flex,
        ),
        GoalStepScreen(
          selectedGoalType: state.goalType,
          scale: s,
          onSelectGoal: _chooseGoal,
        ),
      ],
    ),
    OnboardingStep.height => HeightStepScreen(
      heightUnit: state.heightUnit,
      heightCm: state.heightCm,
      heightFeet: state.heightFeet,
      heightInches: state.heightInches,
      totalHeightInches: state.totalHeightInches,
      scale: s,
      onSelectHeightUnit: _controller.selectHeightUnit,
      onHeightCmChanged: _controller.setHeightCm,
      onHeightCmStep: (cm) => _controller.setHeightCm(cm, persist: true),
      onImperialInchesChanged: _controller.setImperialTotalInches,
      onImperialInchesStep: (inches) =>
          _controller.setImperialTotalInches(inches, persist: true),
      onMeasurementChangeEnd: () => unawaited(_controller.persistDraft()),
    ),
    OnboardingStep.weight => WeightStepScreen(
      weightUnit: state.weightUnit,
      bodyWeight: state.bodyWeight,
      weightMin: state.weightMin,
      weightMax: state.weightMax,
      scale: s,
      onSelectWeightUnit: _controller.selectWeightUnit,
      onBodyWeightChanged: _controller.setBodyWeight,
      onBodyWeightStep: (weight) =>
          _controller.setBodyWeight(weight, persist: true),
      onMeasurementChangeEnd: () => unawaited(_controller.persistDraft()),
    ),
    OnboardingStep.setup => SetupStepScreen(
      selectedLevel: state.experienceLevel,
      selectedEquipment: state.equipment,
      scale: s,
      onSelectLevel: _controller.selectExperienceLevel,
      onToggleEquipment: _controller.toggleEquipment,
    ),
    OnboardingStep.trainingStyles => Column(
      children: [
        TrainingStylesStepScreen(
          selectedStyles: state.exercisePreferences,
          scale: s,
          onToggleStyle: _controller.toggleTrainingStyle,
        ),
        const SizedBox(height: 12),
        CoachingPreferencesEditor(uid: widget.uid),
      ],
    ),
    OnboardingStep.gymStory => Column(
      children: [
        GymViaCard(
          key: const Key('onboarding-plan-ready'),
          highlighted: true,
          child: Row(
            children: [
              const GimoMascotView(size: 54, pose: GimoPose.thumbsUp),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Plan Ready!',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      state.goalType.isEmpty
                          ? 'Your setup is ready. Choose a program from Plan after onboarding.'
                          : 'Your goal: ${onboardingGoalDisplayTitle(state.goalType)}. Choose a program from Plan after onboarding.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GymStoryStepScreen(
          story: state.gymStory,
          enabled: !state.saving,
          scale: s,
          onPromptSelected: _controller.toggleStoryPrompt,
          onStoryChanged: _controller.setGymStory,
        ),
      ],
    ),
    // OnboardingStep.summary => SummaryStepScreen(
    //   state: state,
    //   scale: s,
    //   onBeginEdit: _controller.beginEdit,
    //   onSelectReminderLead: _controller.setReminderLead,
    //   onSelectTheme: _controller.setThemePreference,
    // ),
  };

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final isWelcome = state.step == OnboardingStep.welcome;
        final direction = _controller.navigationDirection;

        return Scaffold(
          key: const ValueKey('onboarding-screen'),
          backgroundColor: palette.background,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    if (!isWelcome)
                      OnboardingTopBar(
                        currentSegment: state.stepIndex,
                        totalSegments: state.totalSetupSteps,
                        canGoBack: state.canGoBack,
                        saving: state.saving,
                        showSkip: state.isOptionalStep,
                        scale: s,
                        onBack: _controller.back,
                        onSkip: _handleSkipStepPressed,
                      ),
                    Expanded(
                      child: ClipRect(
                        child: AnimatedSwitcher(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                                fit: StackFit.expand,
                                alignment: Alignment.topCenter,
                                children: [...previousChildren, ?currentChild],
                              ),
                          transitionBuilder: (child, animation) {
                            if (disableAnimations) return child;
                            final isIncoming =
                                child.key == ValueKey(state.step);
                            final beginOffset = isIncoming
                                ? Offset(0.08 * direction, 0)
                                : Offset(-0.08 * direction, 0);
                            return SlideTransition(
                              position: Tween<Offset>(
                                begin: beginOffset,
                                end: Offset.zero,
                              ).animate(animation),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            );
                          },
                          child: isWelcome
                              ? WelcomeStepScreen(
                                  key: const ValueKey(OnboardingStep.welcome),
                                  firstName: state.firstName,
                                  themePreference: state.themePreference,
                                  scale: s,
                                  onStart: _handlePrimaryPressed,
                                  onToggleTheme:
                                      _controller.toggleThemeFromTopBar,
                                  onSkipToApp: widget.onSkip,
                                )
                              : SingleChildScrollView(
                                  key: ValueKey(state.step),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  padding: EdgeInsets.fromLTRB(
                                    22 * s,
                                    14 * s,
                                    22 * s,
                                    20 * s,
                                  ),
                                  child: _buildSetupStepScreen(state, s),
                                ),
                        ),
                      ),
                    ),
                    if (!isWelcome)
                      OnboardingFooter(
                        state: state,
                        scale: s,
                        onPrimaryPressed: _handlePrimaryPressed,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
