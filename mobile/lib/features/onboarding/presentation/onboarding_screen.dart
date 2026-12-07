import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/device_push_service.dart';
import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../auth/widgets/auth_widgets.dart';
import '../../profile/profile_repository.dart';
import '../data/onboarding_options.dart';
import 'widgets/onboarding_widgets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    required this.initialProfile,
    required this.fallbackDisplayName,
    required this.currentTheme,
    required this.onThemePreview,
    required this.onComplete,
    super.key,
  });

  final Map<String, dynamic> initialProfile;
  final String fallbackDisplayName;
  final ThemeMode currentTheme;
  final ValueChanged<ThemeMode> onThemePreview;
  final ValueChanged<Map<String, dynamic>> onComplete;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _stepIndex = 0;
  int? _editStart;
  int? _editComplete;
  bool _navigationLocked = false;
  bool _saving = false;
  String? _error;

  late int _age;
  late String _heightUnit;
  late int _heightCm;
  late int _heightFeet;
  late int _heightInches;
  late String _weightUnit;
  late int _bodyWeight;

  String _goal = '';
  final Set<String> _exercisePreferences = <String>{};
  String _experience = '';
  final Set<String> _equipment = <String>{};
  late ThemeMode _themePreference;

  bool _remindersEnabled = true;
  int _reminderLeadTime = 30;
  Map<String, dynamic>? _savedProfile;

  OnboardingStep get _step => OnboardingStep.values[_stepIndex];
  bool get _isEditing => _editStart != null;
  int get _weightMin => _weightUnit == 'kg' ? 35 : 77;
  int get _weightMax => _weightUnit == 'kg' ? 250 : 550;

  String get _displayName {
    final fromProfile = (widget.initialProfile['displayName'] as String? ?? '')
        .trim();
    if (fromProfile.isNotEmpty) return fromProfile;
    final fallback = widget.fallbackDisplayName.trim();
    if (fallback.isNotEmpty) return fallback;
    return 'Athlete';
  }

  String get _displayTimezone {
    final fromProfile =
        (widget.initialProfile['displayTimezone'] as String? ?? '').trim();
    return fromProfile.isEmpty ? 'UTC' : fromProfile;
  }

  double get _heightCmToSave => _heightUnit == 'cm'
      ? _heightCm.toDouble()
      : cmFromFeetAndInches(_heightFeet, _heightInches);

  double get _weightKgToSave =>
      _weightUnit == 'kg' ? _bodyWeight.toDouble() : kgFromLb(_bodyWeight);

  bool get _canContinue => switch (_step) {
    OnboardingStep.goal => _goal.isNotEmpty,
    OnboardingStep.exercisePreferences => _exercisePreferences.isNotEmpty,
    OnboardingStep.experience => _experience.isNotEmpty,
    OnboardingStep.equipment => _equipment.isNotEmpty,
    _ => true,
  };

  @override
  void initState() {
    super.initState();
    final countryCode =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    final useImperial = usesImperialUnitsForCountry(countryCode);

    final initialAge = (widget.initialProfile['age'] as num?)?.round();
    _age = initialAge != null ? initialAge.clamp(16, 80) : 25;

    final initialHeightCm = (widget.initialProfile['heightCm'] as num?)
        ?.round();
    _heightCm = initialHeightCm != null ? initialHeightCm.clamp(120, 230) : 175;
    final (ft, inches) = feetAndInchesFromCm(_heightCm);
    _heightFeet = ft.clamp(4, 7);
    _heightInches = inches.clamp(0, 11);
    _heightUnit = useImperial ? 'ft' : 'cm';

    final initialWeightKg =
        (widget.initialProfile['weightKg'] as num?)?.toDouble() ?? 75.0;
    _weightUnit = useImperial ? 'lb' : 'kg';
    _bodyWeight = useImperial
        ? lbFromKg(initialWeightKg).clamp(77, 550)
        : initialWeightKg.round().clamp(35, 250);

    _themePreference = widget.initialProfile['themePreference'] is String
        ? themeModeFromBackend(
            widget.initialProfile['themePreference'] as String?,
          )
        : widget.currentTheme;

    if (widget.initialProfile['workoutRemindersEnabled'] is bool) {
      _remindersEnabled =
          widget.initialProfile['workoutRemindersEnabled'] as bool;
    }
    final initialLead =
        (widget.initialProfile['defaultReminderLeadMinutes'] as num?)?.round();
    if (initialLead != null && const [15, 30, 60].contains(initialLead)) {
      _reminderLeadTime = initialLead;
    }
  }

  void _selectHeightUnit(String unit) {
    if (unit == _heightUnit) return;
    setState(() {
      if (unit == 'ft') {
        final (ft, inches) = feetAndInchesFromCm(_heightCm);
        _heightFeet = ft.clamp(4, 7);
        _heightInches = inches.clamp(0, 11);
      } else {
        _heightCm = cmFromFeetAndInches(
          _heightFeet,
          _heightInches,
        ).round().clamp(120, 230);
      }
      _heightUnit = unit;
    });
  }

  void _selectWeightUnit(String unit) {
    if (unit == _weightUnit) return;
    setState(() {
      _bodyWeight = unit == 'lb'
          ? lbFromKg(_bodyWeight.toDouble()).clamp(77, 550)
          : kgFromLb(_bodyWeight).round().clamp(35, 250);
      _weightUnit = unit;
    });
  }

  bool _acceptNavigation() {
    if (_navigationLocked || _saving) return false;
    _navigationLocked = true;
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigationLocked = false;
    });
    return true;
  }

  void _beginEdit(OnboardingStep start, [OnboardingStep? complete]) {
    if (!_acceptNavigation()) return;
    setState(() {
      _error = null;
      _editStart = start.index;
      _editComplete = (complete ?? start).index;
      _stepIndex = start.index;
    });
  }

  void _back() {
    if (!_acceptNavigation()) return;
    setState(() => _error = null);
    if (_isEditing && _stepIndex == _editStart) {
      setState(() {
        _stepIndex = OnboardingStep.summary.index;
        _editStart = null;
        _editComplete = null;
      });
      return;
    }
    if (_step == OnboardingStep.notifications) {
      return;
    }
    if (_stepIndex > 0) {
      setState(() => _stepIndex--);
    }
  }

  Future<void> _next() async {
    if (!_canContinue) return;
    if (!_acceptNavigation()) return;

    if (_step == OnboardingStep.summary) {
      await _submitOnboarding();
      return;
    }

    if (_step == OnboardingStep.notifications) {
      await _submitReminders(skipped: !_remindersEnabled);
      return;
    }

    if (_editComplete == _stepIndex) {
      setState(() {
        _stepIndex = OnboardingStep.summary.index;
        _editStart = null;
        _editComplete = null;
      });
      return;
    }

    if (_stepIndex < OnboardingStep.values.length - 1) {
      setState(() {
        _error = null;
        _stepIndex++;
      });
    }
  }

  Map<String, Object?> _buildProfilePayload({
    required bool remindersEnabled,
    required int reminderLeadMinutes,
  }) => {
    'displayName': _displayName,
    'age': _age,
    'heightCm': _heightCmToSave,
    'weightKg': _weightKgToSave,
    'experienceLevel': experienceLevelForId(_experience),
    'primaryGoal': goalTitleForId(_goal),
    'preferredTrainingStyles': trainingStylesBackendValue(_exercisePreferences),
    'availableEquipment': equipmentBackendValue(_equipment),
    'themePreference': themeModeToBackend(_themePreference),
    'workoutRemindersEnabled': remindersEnabled,
    'defaultReminderLeadMinutes': reminderLeadMinutes,
    'displayTimezone': _displayTimezone,
  };

  Future<void> _submitOnboarding() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(profileRepositoryProvider)
          .completeOnboarding(
            _buildProfilePayload(
              remindersEnabled: _remindersEnabled,
              reminderLeadMinutes: _reminderLeadTime,
            ),
          );
      if (!mounted) return;
      setState(() {
        _savedProfile = saved;
        _saving = false;
        _stepIndex = OnboardingStep.notifications.index;
      });
    } catch (error, stackTrace) {
      debugPrint('Onboarding save failed: $error');
      if (error is DioException) {
        debugPrint(
          'Onboarding HTTP ${error.response?.statusCode} '
          '${error.requestOptions.uri} -> ${error.response?.data}',
        );
      } else {
        debugPrint('$stackTrace');
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _describeSaveError(error);
      });
    }
  }

  String _describeSaveError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['error'] is String) {
        final serverMessage = (data['error'] as String).trim();
        if (serverMessage.isNotEmpty) {
          return serverMessage;
        }
      }
      if (error.requestOptions.baseUrl.trim().isEmpty) {
        return 'Server address is not configured (missing API_BASE_URL).';
      }
      final status = error.response?.statusCode;
      if (status != null) {
        return 'Could not save your setup (HTTP $status). Please try again.';
      }
      return 'Could not reach the server. Check your connection and try again.';
    }
    return 'Could not save your setup. Please check your connection and try again.';
  }

  Future<void> _submitReminders({required bool skipped}) async {
    final enabled = !skipped && _remindersEnabled;
    final leadMinutes = enabled ? _reminderLeadTime : 0;
    setState(() {
      _saving = true;
      _error = null;
    });
    var latestProfile =
        _savedProfile ??
        {
          ...widget.initialProfile,
          ..._buildProfilePayload(
            remindersEnabled: enabled,
            reminderLeadMinutes: leadMinutes,
          ),
          'onboardingCompleted': true,
        };
    try {
      latestProfile = await ref
          .read(profileRepositoryProvider)
          .save(
            _buildProfilePayload(
              remindersEnabled: enabled,
              reminderLeadMinutes: leadMinutes,
            ),
          );
    } catch (_) {
      // Onboarding is already completed on the server; keep the flow moving
      // even if this preference update hits a transient error.
      latestProfile = {
        ...latestProfile,
        'workoutRemindersEnabled': enabled,
        'defaultReminderLeadMinutes': leadMinutes,
      };
    }

    if (!mounted) return;
    _savedProfile = latestProfile;

    if (!enabled) {
      setState(() => _saving = false);
      widget.onComplete(latestProfile);
      return;
    }

    setState(() {
      _saving = false;
      _stepIndex = OnboardingStep.permission.index;
    });
  }

  Future<void> _enableNotificationsAndFinish() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(devicePushServiceProvider).registerReminders();
    } catch (_) {
      // Best-effort push activation; never block entering the app.
    }
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onComplete(
      _savedProfile ??
          {...widget.initialProfile, 'onboardingCompleted': true},
    );
  }

  void _finishWithoutPermission() {
    if (_saving) return;
    widget.onComplete(
      _savedProfile ??
          {...widget.initialProfile, 'onboardingCompleted': true},
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return Scaffold(
      key: const ValueKey('onboarding-screen'),
      backgroundColor: colors.background,
      body: AuthBackdrop(
        scale: s,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  _topBar(context, s),
                  Expanded(
                    child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              fit: StackFit.expand,
                              alignment: Alignment.topCenter,
                              children: [...previousChildren, ?currentChild],
                            ),
                        transitionBuilder: (child, animation) =>
                            FadeTransition(opacity: animation, child: child),
                        child: SingleChildScrollView(
                          key: ValueKey(_step),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(
                            24 * s,
                            16 * s,
                            24 * s,
                            22 * s,
                          ),
                          child: _stepContent(context, s),
                        ),
                      ),
                    ),
                  ),
                  _footer(context, s),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, double s) {
    final colors = context.gym;
    final canGoBack =
        (_stepIndex > 0 && _step != OnboardingStep.notifications) || _isEditing;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 10 * s, 24 * s, 7 * s),
      child: Row(
        children: [
          SizedBox(
            width: 44 * s,
            height: 44 * s,
            child: Visibility(
              visible: canGoBack,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: IconButton(
                key: const ValueKey('onboarding-back'),
                onPressed: _saving ? null : _back,
                tooltip: 'Go to previous step',
                icon: Icon(
                  Icons.chevron_left,
                  color: colors.text,
                  size: 27 * s,
                ),
              ),
            ),
          ),
          SizedBox(width: 7 * s),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3 * s),
              child: LinearProgressIndicator(
                value: (_stepIndex + 1) / OnboardingStep.values.length,
                minHeight: 4 * s,
                backgroundColor: colors.hairline,
                valueColor: AlwaysStoppedAnimation(colors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, double s) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;

    return Container(
      padding: EdgeInsets.fromLTRB(24 * s, 12 * s, 24 * s, 20 * s),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: .94),
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            Padding(
              padding: EdgeInsets.only(bottom: 10 * s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, color: errorColor, size: 17 * s),
                  SizedBox(width: 8 * s),
                  Expanded(
                    child: Text(
                      _error!,
                      style: GymTypography.body(
                        color: errorColor,
                        fontSize: 12 * s,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_step == OnboardingStep.permission) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-enable-notifications'),
              label: 'ENABLE NOTIFICATIONS',
              isLoading: _saving,
              onPressed: _enableNotificationsAndFinish,
              scale: s,
            ),
            SizedBox(height: 4 * s),
            TextButton(
              key: const ValueKey('onboarding-maybe-later'),
              onPressed: _saving ? null : _finishWithoutPermission,
              child: Text(
                'Maybe Later',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 13 * s,
                ),
              ),
            ),
          ] else if (_step == OnboardingStep.notifications) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: 'CONTINUE',
              isLoading: _saving,
              onPressed: _next,
              scale: s,
            ),
            SizedBox(height: 4 * s),
            TextButton(
              key: const ValueKey('onboarding-skip-reminders'),
              onPressed: _saving ? null : () => _submitReminders(skipped: true),
              child: Text(
                'Skip for now',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 13 * s,
                ),
              ),
            ),
          ] else
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: _step == OnboardingStep.summary
                  ? 'CREATE MY PLAN'
                  : _isEditing && _stepIndex == _editComplete
                  ? 'SAVE CHANGES'
                  : 'CONTINUE',
              isLoading: _saving,
              onPressed: _canContinue ? _next : null,
              scale: s,
            ),
        ],
      ),
    );
  }

  Widget _stepContent(BuildContext context, double s) => switch (_step) {
    OnboardingStep.age => _ageStep(context, s),
    OnboardingStep.body => _bodyStep(context, s),
    OnboardingStep.goal => _choiceStep(
      context,
      s,
      eyebrow: 'Your direction',
      title: "What's your main goal?",
      subtitle: 'Choose one for now. You can change it anytime.',
      options: onboardingGoals,
      selected: _goal,
      onSelected: (id) => setState(() => _goal = id),
    ),
    OnboardingStep.exercisePreferences => _exerciseStep(context, s),
    OnboardingStep.experience => _choiceStep(
      context,
      s,
      eyebrow: 'Your experience',
      title: 'Where are you starting?',
      subtitle: 'This helps us match the right level of training structure.',
      options: experienceLevels,
      selected: _experience,
      onSelected: (id) => setState(() => _experience = id),
    ),
    OnboardingStep.equipment => _equipmentStep(context, s),
    OnboardingStep.theme => _themeStep(context, s),
    OnboardingStep.summary => _summaryStep(context, s),
    OnboardingStep.notifications => _notificationsStep(context, s),
    OnboardingStep.permission => _permissionStep(context, s),
  };

  Widget _ageStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StepTitle(
            eyebrow: 'About you',
            title: 'How old are you?',
            subtitle:
                'We use this to personalize guidance and recovery targets.',
            scale: s,
          ),
        ),
        SizedBox(height: 20 * s),
        Container(
          padding: EdgeInsets.all(12 * s),
          decoration: BoxDecoration(
            color: colors.green.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14 * s),
            border: Border.all(color: colors.green.withValues(alpha: .22)),
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle, color: colors.green, size: 22 * s),
              SizedBox(width: 9 * s),
              Expanded(
                child: Text(
                  'You must be at least 16 to use GymTracker.',
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 12 * s,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 44 * s),
        Text(
          '$_age',
          style: GymTypography.display(
            color: colors.accent,
            fontSize: 68 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          'YEARS OLD',
          style: onboardingLabelStyle(context, s).copyWith(
            letterSpacing: 2 * s,
          ),
        ),
        SizedBox(height: 27 * s),
        Slider(
          value: _age.toDouble(),
          min: 16,
          max: 80,
          divisions: 64,
          activeColor: colors.accent,
          inactiveColor: colors.hairline,
          onChanged: (value) => setState(() => _age = value.round()),
        ),
        SizedBox(height: 9 * s),
        Text(
          'Drag the ruler to choose your age',
          style: GymTypography.body(color: colors.muted, fontSize: 12 * s),
        ),
      ],
    );
  }

  Widget _bodyStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Body basics',
          title: 'Your height and weight',
          subtitle:
              'This helps personalize your progress view. You can update it anytime.',
          scale: s,
        ),
        SizedBox(height: 20 * s),
        MeasurementCard(
          label: 'Height',
          scale: s,
          trailing: InlineUnitToggle(
            values: const ['cm', 'ft'],
            selected: _heightUnit,
            onSelected: _selectHeightUnit,
            scale: s,
          ),
          child: _heightUnit == 'cm'
              ? StepperValue(
                  value: '$_heightCm',
                  unit: 'cm',
                  onMinus: () => setState(
                    () => _heightCm = (_heightCm - 1).clamp(120, 230),
                  ),
                  onPlus: () => setState(
                    () => _heightCm = (_heightCm + 1).clamp(120, 230),
                  ),
                  scale: s,
                )
              : Row(
                  children: [
                    Expanded(
                      child: _ImperialStepperBox(
                        value: _heightFeet,
                        unit: 'ft',
                        onMinus: () => setState(
                          () => _heightFeet = (_heightFeet - 1).clamp(4, 7),
                        ),
                        onPlus: () => setState(
                          () => _heightFeet = (_heightFeet + 1).clamp(4, 7),
                        ),
                        scale: s,
                      ),
                    ),
                    SizedBox(width: 10 * s),
                    Expanded(
                      child: _ImperialStepperBox(
                        value: _heightInches,
                        unit: 'in',
                        onMinus: () => setState(
                          () => _heightInches = (_heightInches - 1).clamp(0, 11),
                        ),
                        onPlus: () => setState(
                          () => _heightInches = (_heightInches + 1).clamp(0, 11),
                        ),
                        scale: s,
                      ),
                    ),
                  ],
                ),
        ),
        SizedBox(height: 12 * s),
        MeasurementCard(
          label: 'Current weight',
          scale: s,
          trailing: InlineUnitToggle(
            values: const ['kg', 'lb'],
            selected: _weightUnit,
            onSelected: _selectWeightUnit,
            scale: s,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$_bodyWeight',
                    style: GymTypography.display(
                      color: colors.accent,
                      fontSize: 45 * s,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: 7 * s, left: 6 * s),
                    child: Text(
                      _weightUnit,
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 15 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: _bodyWeight.toDouble().clamp(
                  _weightMin.toDouble(),
                  _weightMax.toDouble(),
                ),
                min: _weightMin.toDouble(),
                max: _weightMax.toDouble(),
                activeColor: colors.accent,
                inactiveColor: colors.hairline,
                onChanged: (value) =>
                    setState(() => _bodyWeight = value.round()),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _choiceStep(
    BuildContext context,
    double s, {
    required String eyebrow,
    required String title,
    required String subtitle,
    required List<ChoiceOption> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      StepTitle(
        eyebrow: eyebrow,
        title: title,
        subtitle: subtitle,
        scale: s,
      ),
      SizedBox(height: 18 * s),
      ...options.map(
        (option) => Padding(
          padding: EdgeInsets.only(bottom: 10 * s),
          child: ChoiceCard(
            option: option,
            selected: selected == option.id,
            onTap: () => onSelected(option.id),
            scale: s,
          ),
        ),
      ),
    ],
  );

  Widget _exerciseStep(BuildContext context, double s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      StepTitle(
        eyebrow: 'Training style',
        title: 'What do you enjoy?',
        subtitle:
            'Choose up to three styles. We’ll keep your experience relevant.',
        scale: s,
      ),
      SizedBox(height: 13 * s),
      Align(
        alignment: Alignment.centerRight,
        child: Text(
          '${_exercisePreferences.length}/3 selected',
          style: GymTypography.body(
            color: context.gym.accent,
            fontSize: 12 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      SizedBox(height: 9 * s),
      _choiceGrid(
        context,
        s,
        exercisePreferenceOptions,
        _exercisePreferences,
        max: 3,
      ),
    ],
  );

  Widget _equipmentStep(BuildContext context, double s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      StepTitle(
        eyebrow: 'Your setup',
        title: 'What can you train with?',
        subtitle: 'Select everything you have regular access to.',
        scale: s,
      ),
      SizedBox(height: 22 * s),
      _choiceGrid(context, s, equipmentOptions, _equipment),
    ],
  );

  Widget _choiceGrid(
    BuildContext context,
    double s,
    List<ChoiceOption> options,
    Set<String> selected, {
    int? max,
  }) {
    final colors = context.gym;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10 * s,
      crossAxisSpacing: 10 * s,
      childAspectRatio: 1.55,
      children: options.map((option) {
        final active = selected.contains(option.id);
        final disabled = !active && max != null && selected.length >= max;
        return Opacity(
          opacity: disabled ? .38 : 1,
          child: SelectablePanel(
            selected: active,
            scale: s,
            onTap: disabled
                ? null
                : () => setState(
                    () => active
                        ? selected.remove(option.id)
                        : selected.add(option.id),
                  ),
            padding: EdgeInsets.all(12 * s),
            child: Row(
              children: [
                Text(option.emoji, style: TextStyle(fontSize: 22 * s)),
                SizedBox(width: 8 * s),
                Expanded(
                  child: Text(
                    option.title,
                    style: GymTypography.body(
                      color: colors.text,
                      fontSize: 12 * s,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ),
                Icon(
                  active ? Icons.check_circle : Icons.add_circle_outline,
                  size: 18 * s,
                  color: active ? colors.accent : colors.muted,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _themeStep(BuildContext context, double s) {
    final colors = context.gym;
    const options = [
      (
        ThemeMode.dark,
        Icons.dark_mode_outlined,
        'Dark',
        'Easy on the eyes in low light',
      ),
      (
        ThemeMode.light,
        Icons.light_mode_outlined,
        'Light',
        'Crisp and clear during the day',
      ),
      (
        ThemeMode.system,
        Icons.devices_outlined,
        'System',
        'Match your device automatically',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Make it yours',
          title: 'Choose your look',
          subtitle:
              'Your selection previews instantly and can be changed later.',
          scale: s,
        ),
        SizedBox(height: 23 * s),
        ...options.map(
          (option) => Padding(
            padding: EdgeInsets.only(bottom: 11 * s),
            child: SelectablePanel(
              selected: _themePreference == option.$1,
              scale: s,
              onTap: () {
                setState(() => _themePreference = option.$1);
                widget.onThemePreview(option.$1);
              },
              child: Row(
                children: [
                  Container(
                    width: 45 * s,
                    height: 45 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(14 * s),
                    ),
                    child: Icon(
                      option.$2,
                      color: colors.accent,
                      size: 23 * s,
                    ),
                  ),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.$3,
                          style: GymTypography.body(
                            color: colors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 14 * s,
                          ),
                        ),
                        Text(
                          option.$4,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 11.5 * s,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _themePreference == option.$1
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: _themePreference == option.$1
                        ? colors.accent
                        : colors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryStep(BuildContext context, double s) {
    final colors = context.gym;
    final name = _displayName;
    final goalOption = onboardingGoals
        .where((item) => item.id == _goal)
        .firstOrNull;
    final experienceOption = experienceLevels
        .where((item) => item.id == _experience)
        .firstOrNull;
    final nameParts = name.split(RegExp(r'\s+'));
    final initials = nameParts
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final themeLabel = switch (_themePreference) {
      ThemeMode.dark => 'Dark',
      ThemeMode.light => 'Light',
      ThemeMode.system => 'System',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(15 * s),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.accent.withValues(alpha: .22), colors.card],
            ),
            borderRadius: BorderRadius.circular(20 * s),
            border: Border.all(color: colors.accent.withValues(alpha: .28)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26 * s,
                backgroundColor: colors.accent,
                child: Text(
                  initials.isEmpty ? 'AT' : initials,
                  style: GymTypography.display(
                    color: Colors.white,
                    fontSize: 17 * s,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR PLAN IS READY',
                      style: onboardingLabelStyle(context, s).copyWith(
                        color: colors.accent,
                        fontSize: 9.5 * s,
                      ),
                    ),
                    Text(
                      "$name's Setup",
                      style: GymTypography.display(
                        color: colors.text,
                        fontSize: 23 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${experienceOption?.title ?? 'Not selected'} · $themeLabel theme',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 11 * s,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12 * s),
        Row(
          children: [
            Expanded(
              child: SummaryStat(
                label: 'Age',
                value: '$_age',
                unit: 'years',
                onTap: () => _beginEdit(OnboardingStep.age),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Height',
                value: _heightUnit == 'cm'
                    ? '$_heightCm'
                    : "$_heightFeet'$_heightInches\"",
                unit: _heightUnit == 'cm' ? 'cm' : 'ft · in',
                onTap: () => _beginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Weight',
                value: '$_bodyWeight',
                unit: _weightUnit,
                onTap: () => _beginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
          ],
        ),
        SizedBox(height: 12 * s),
        InkWell(
          onTap: () => _beginEdit(OnboardingStep.goal),
          borderRadius: BorderRadius.circular(18 * s),
          child: Container(
            padding: EdgeInsets.all(15 * s),
            decoration: onboardingCardDecoration(
              context,
              radius: 18 * s,
              scale: s,
            ),
            child: Row(
              children: [
                Text(
                  goalOption?.emoji ?? '🎯',
                  style: TextStyle(fontSize: 30 * s),
                ),
                SizedBox(width: 11 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MAIN GOAL',
                        style: onboardingLabelStyle(context, s).copyWith(
                          fontSize: 9 * s,
                        ),
                      ),
                      Text(
                        goalOption?.title ?? 'Not selected',
                        style: GymTypography.body(
                          color: colors.text,
                          fontSize: 16 * s,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        experienceOption?.title ?? 'Not selected',
                        style: GymTypography.body(
                          color: colors.accent,
                          fontSize: 11.5 * s,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                CircleAvatar(
                  backgroundColor: colors.accent,
                  child: Text(
                    'GO',
                    style: GymTypography.display(
                      color: Colors.white,
                      fontSize: 12 * s,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Training style',
          value: '${_exercisePreferences.length} selected',
          onEdit: () => _beginEdit(OnboardingStep.exercisePreferences),
          scale: s,
          child: Wrap(
            spacing: 6 * s,
            runSpacing: 6 * s,
            children: _exercisePreferences.map((id) {
              final item = exercisePreferenceOptions.firstWhere(
                (option) => option.id == id,
              );
              return _chip(context, '${item.emoji} ${item.title}', s);
            }).toList(),
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Equipment',
          value: '${_equipment.length} selected',
          onEdit: () => _beginEdit(OnboardingStep.equipment),
          scale: s,
          child: Wrap(
            spacing: 6 * s,
            runSpacing: 6 * s,
            children: _equipment.map((id) {
              final item = equipmentOptions.firstWhere(
                (option) => option.id == id,
              );
              return _chip(context, '${item.emoji} ${item.title}', s);
            }).toList(),
          ),
        ),
        SizedBox(height: 10 * s),
        Wrap(
          spacing: 7 * s,
          runSpacing: 7 * s,
          children: [
            _settingChip(
              context,
              'Experience: ${experienceOption?.title ?? '—'}',
              () => _beginEdit(OnboardingStep.experience),
              s,
            ),
            _settingChip(
              context,
              'Theme: $themeLabel',
              () => _beginEdit(OnboardingStep.theme),
              s,
            ),
          ],
        ),
      ],
    );
  }

  Widget _notificationsStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Stay consistent',
          title: 'Workout reminders',
          subtitle:
              'Get a gentle reminder before a scheduled training session.',
          scale: s,
        ),
        SizedBox(height: 24 * s),
        SelectablePanel(
          selected: _remindersEnabled,
          scale: s,
          onTap: () => setState(() => _remindersEnabled = !_remindersEnabled),
          child: Row(
            children: [
              Container(
                width: 44 * s,
                height: 44 * s,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14 * s),
                ),
                child: Text('🔔', style: TextStyle(fontSize: 22 * s)),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workout reminders',
                      style: GymTypography.body(
                        color: colors.text,
                        fontSize: 14 * s,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _remindersEnabled
                          ? 'Reminders are on'
                          : 'Reminders are off',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 11.5 * s,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _remindersEnabled,
                activeThumbColor: colors.accent,
                onChanged: (value) => setState(() => _remindersEnabled = value),
              ),
            ],
          ),
        ),
        SizedBox(height: 25 * s),
        Opacity(
          opacity: _remindersEnabled ? 1 : .4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('REMIND ME BEFORE', style: onboardingLabelStyle(context, s)),
              SizedBox(height: 10 * s),
              Row(
                children: [15, 30, 60]
                    .map(
                      (value) => Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: value == 60 ? 0 : 8 * s,
                          ),
                          child: SelectablePanel(
                            selected: _reminderLeadTime == value,
                            scale: s,
                            onTap: _remindersEnabled
                                ? () =>
                                      setState(() => _reminderLeadTime = value)
                                : null,
                            child: Column(
                              children: [
                                Text(
                                  '$value',
                                  style: GymTypography.display(
                                    color: colors.text,
                                    fontSize: 25 * s,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'min',
                                  style: GymTypography.body(
                                    color: colors.muted,
                                    fontSize: 11 * s,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _permissionStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      children: [
        SizedBox(height: 30 * s),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 150 * s,
              height: 150 * s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(alpha: .08),
                border: Border.all(color: colors.accent.withValues(alpha: .15)),
              ),
            ),
            Container(
              width: 102 * s,
              height: 102 * s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(alpha: .15),
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .25),
                    blurRadius: 30 * s,
                  ),
                ],
              ),
              child: Text('🔔', style: TextStyle(fontSize: 48 * s)),
            ),
          ],
        ),
        SizedBox(height: 25 * s),
        StepTitle(
          eyebrow: 'One last thing',
          title: 'Never miss a workout',
          subtitle:
              'Enable notifications to get your workout reminder at the right time.',
          centered: true,
          scale: s,
        ),
        SizedBox(height: 24 * s),
        ...[
          ('Training reminders', 'Get notified before scheduled sessions.'),
          ('Progress moments', 'Celebrate streaks and new personal records.'),
          ('You stay in control', 'Turn notifications off anytime in Profile.'),
        ].map(
          (item) => Padding(
            padding: EdgeInsets.only(bottom: 12 * s),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13 * s,
                  backgroundColor: colors.green.withValues(alpha: .14),
                  child: Icon(Icons.check, color: colors.green, size: 16 * s),
                ),
                SizedBox(width: 11 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.$1,
                        style: GymTypography.body(
                          color: colors.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 13 * s,
                        ),
                      ),
                      Text(
                        item.$2,
                        style: GymTypography.body(
                          color: colors.muted,
                          fontSize: 11 * s,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(BuildContext context, String text, double s) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 6 * s),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(20 * s),
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        text,
        style: GymTypography.body(
          color: colors.text,
          fontSize: 10.5 * s,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _settingChip(
    BuildContext context,
    String text,
    VoidCallback onTap,
    double s,
  ) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20 * s),
    child: _chip(context, text, s),
  );
}

class _ImperialStepperBox extends StatelessWidget {
  const _ImperialStepperBox({
    required this.value,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
    required this.scale,
  });

  final int value;
  final String unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6 * scale, vertical: 6 * scale),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(13 * scale),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onMinus,
            constraints: BoxConstraints.tightFor(
              width: 34 * scale,
              height: 34 * scale,
            ),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.remove, color: colors.accent, size: 18 * scale),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: '$value',
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: GymTypography.body(
                      color: colors.muted,
                      fontSize: 12 * scale,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: GymTypography.display(
                color: colors.accent,
                fontSize: 24 * scale,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onPlus,
            constraints: BoxConstraints.tightFor(
              width: 34 * scale,
              height: 34 * scale,
            ),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.add, color: colors.accent, size: 18 * scale),
          ),
        ],
      ),
    );
  }
}
