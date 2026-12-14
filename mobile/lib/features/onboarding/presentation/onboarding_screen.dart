import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../auth/widgets/auth_widgets.dart';
import '../../goals_preferences/goals_preferences_repository.dart';
import '../../goals_preferences/privacy_access_scene.dart';
import '../../profile/profile_repository.dart';
import '../data/onboarding_draft_store.dart';
import '../data/onboarding_options.dart';
import 'widgets/gym_story_editor.dart';
import 'widgets/gym_story_step.dart';
import 'widgets/onboarding_widgets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    required this.initialProfile,
    required this.fallbackDisplayName,
    required this.currentTheme,
    required this.onThemePreview,
    required this.onComplete,
    this.uid = '',
    super.key,
  });

  final String uid;
  final Map<String, dynamic> initialProfile;
  final String fallbackDisplayName;
  final ThemeMode currentTheme;
  final ValueChanged<ThemeMode> onThemePreview;
  final ValueChanged<Map<String, dynamic>> onComplete;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  final _gymStoryController = TextEditingController();

  int _stepIndex = 0;
  int? _editStart;
  int? _editComplete;
  bool _navigationLocked = false;
  bool _saving = false;
  String? _error;

  String _goalType = '';
  String _sex = '';
  String _experienceLevel = '';
  late int _age;
  late String _heightUnit;
  late int _heightCm;
  late int _heightFeet;
  late int _heightInches;
  late String _weightUnit;
  late int _bodyWeight;

  final Set<String> _equipment = <String>{};
  final Set<String> _exercisePreferences = <String>{};
  late ThemeMode _themePreference;

  bool _allowTracking = false;
  bool _allowFriendRequests = true;
  bool _allowWorkoutSharing = false;

  bool _remindersEnabled = true;
  int _reminderLeadTime = 30;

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

  String get _firstName {
    final parts = _displayName.split(RegExp(r'\s+'));
    return parts.first.isEmpty ? 'Athlete' : parts.first;
  }

  String get _displayTimezone {
    final fromProfile =
        (widget.initialProfile['displayTimezone'] as String? ?? '').trim();
    return fromProfile.isEmpty ? 'UTC' : fromProfile;
  }

  GoalTypeOption get _selectedGoalOption =>
      goalTypeOptionFor(_goalType.isEmpty ? 'Strength' : _goalType);

  String get _primaryGoalToSave => _selectedGoalOption.defaultTemplate;

  String _goalDisplayTitle(String type) => switch (type) {
    'Strength' => 'Get stronger',
    'Hypertrophy' => 'Build muscle',
    'Endurance' => 'Improve stamina',
    'FatLoss' => 'Lose body fat',
    'OverallFitness' => 'Improve overall fitness',
    _ => goalTypeOptionFor(type).title,
  };

  String _goalDisplayDescription(String type) => switch (type) {
    'Strength' => 'Lift more weight over time.',
    'Hypertrophy' => 'Grow muscle with consistent training.',
    'Endurance' => 'Build stamina to keep moving longer.',
    'FatLoss' => 'Train regularly to support fat loss.',
    'OverallFitness' => 'Build strength and stamina together.',
    _ => goalTypeOptionFor(type).description,
  };

  IconData _goalDisplayIcon(String type) => goalTypeOptionFor(type).icon;

  double get _heightCmToSave => _heightUnit == 'cm'
      ? _heightCm.toDouble()
      : cmFromFeetAndInches(_heightFeet, _heightInches);

  double get _weightKgToSave =>
      _weightUnit == 'kg' ? _bodyWeight.toDouble() : kgFromLb(_bodyWeight);

  int get _totalHeightInches =>
      ((_heightFeet * 12) + _heightInches).clamp(48, 90);

  bool get _canContinue => switch (_step) {
    OnboardingStep.goal => _goalType.isNotEmpty,
    OnboardingStep.body => _sex.isNotEmpty,
    OnboardingStep.experienceLevel => _experienceLevel.isNotEmpty,
    OnboardingStep.gymStory => _gymStoryController.text.trim().length <= 1500,
    OnboardingStep.equipment => _equipment.isNotEmpty,
    _ => true,
  };

  bool get _isOptionalStepEmpty => switch (_step) {
    OnboardingStep.gymStory => _gymStoryController.text.trim().isEmpty,
    OnboardingStep.trainingStyles => _exercisePreferences.isEmpty,
    _ => false,
  };

  @override
  void initState() {
    super.initState();

    final countryCode =
        WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    final useImperial = usesImperialUnitsForCountry(countryCode);

    final initialAge = (widget.initialProfile['age'] as num?)?.round();
    _age = initialAge != null ? initialAge.clamp(16, 80) : 25;

    _sex = sexIdFromBackend(widget.initialProfile['sex'] as String?);
    _experienceLevel = experienceIdFromBackend(
      widget.initialProfile['experienceLevel'] as String?,
    );

    final initialHeightCm = (widget.initialProfile['heightCm'] as num?)
        ?.round();
    _heightCm = initialHeightCm != null ? initialHeightCm.clamp(120, 230) : 175;
    final (ft, inches) = feetAndInchesFromCm(_heightCm);
    _heightFeet = ft.clamp(4, 7);
    _heightInches = inches.clamp(0, 11);
    _heightUnit = useImperial ? 'ft' : 'cm';

    final initialWeightKg =
        (widget.initialProfile['weightKg'] as num?)?.toDouble() ?? 75.0;
    if (useImperial) {
      _weightUnit = 'lb';
      _bodyWeight = lbFromKg(initialWeightKg).clamp(77, 550);
    } else {
      _weightUnit = 'kg';
      _bodyWeight = initialWeightKg.round().clamp(35, 250);
    }

    // Keep the currently active theme (e.g. Light after sign-out/re-register)
    // instead of letting a brand-new backend default ('dark') override it.
    _themePreference = widget.currentTheme;

    _equipment.addAll(
      equipmentIdsFromBackend(
        widget.initialProfile['availableEquipment'] as String?,
      ),
    );
    _exercisePreferences.addAll(
      trainingStyleIdsFromBackend(
        widget.initialProfile['preferredTrainingStyles'] as String?,
      ),
    );

    final existingGoal = (widget.initialProfile['primaryGoal'] as String? ?? '')
        .trim();
    if (existingGoal.isNotEmpty) {
      final matched = goalTypeOptions.where(
        (o) =>
            o.defaultTemplate.toLowerCase() == existingGoal.toLowerCase() ||
            o.apiType.toLowerCase() == existingGoal.toLowerCase() ||
            o.title.toLowerCase() == existingGoal.toLowerCase(),
      );
      _goalType = matched.isNotEmpty ? matched.first.apiType : 'Strength';
    }

    final existingStory = (widget.initialProfile['gymStory'] as String? ?? '')
        .trim();
    if (existingStory.isNotEmpty) {
      _gymStoryController.text = existingStory;
    }

    if (widget.initialProfile['allowTracking'] is bool) {
      _allowTracking = widget.initialProfile['allowTracking'] as bool;
    }
    if (widget.initialProfile['allowFriendRequests'] is bool) {
      _allowFriendRequests =
          widget.initialProfile['allowFriendRequests'] as bool;
    }
    if (widget.initialProfile['allowWorkoutSharing'] is bool) {
      _allowWorkoutSharing =
          widget.initialProfile['allowWorkoutSharing'] as bool;
    }

    if (widget.initialProfile['workoutRemindersEnabled'] is bool) {
      _remindersEnabled =
          widget.initialProfile['workoutRemindersEnabled'] as bool;
    }
    final initialLead =
        (widget.initialProfile['defaultReminderLeadMinutes'] as num?)?.round();
    if (initialLead != null && const [15, 30, 60].contains(initialLead)) {
      _reminderLeadTime = initialLead;
    } else if (initialLead == 0) {
      _remindersEnabled = false;
    }

    WidgetsBinding.instance.addObserver(this);
    unawaited(_restoreDraft());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_persistDraft());
    }
  }

  String get _cacheUid {
    final explicit = widget.uid.trim();
    if (explicit.isNotEmpty) return explicit;
    return (widget.initialProfile['firebaseUid'] as String? ?? '').trim();
  }

  Map<String, dynamic> _serializeDraft() => {
    'stepIndex': _stepIndex,
    'goalType': _goalType,
    'sex': _sex,
    'experienceLevel': _experienceLevel,
    'age': _age,
    'heightUnit': _heightUnit,
    'heightCm': _heightCm,
    'heightFeet': _heightFeet,
    'heightInches': _heightInches,
    'weightUnit': _weightUnit,
    'bodyWeight': _bodyWeight,
    'gymStory': _gymStoryController.text,
    'equipment': _equipment.toList(),
    'exercisePreferences': _exercisePreferences.toList(),
    'themePreference': themeModeToBackend(_themePreference),
    'allowTracking': _allowTracking,
    'allowFriendRequests': _allowFriendRequests,
    'allowWorkoutSharing': _allowWorkoutSharing,
    'remindersEnabled': _remindersEnabled,
    'reminderLeadTime': _reminderLeadTime,
  };

  Future<void> _persistDraft() async {
    final uid = _cacheUid;
    if (uid.isEmpty) return;
    await ref.read(onboardingDraftStoreProvider).save(uid, _serializeDraft());
  }

  Future<void> _restoreDraft() async {
    final uid = _cacheUid;
    if (uid.isEmpty) return;
    final draft = await ref.read(onboardingDraftStoreProvider).load(uid);
    if (draft == null || !mounted) return;

    setState(() {
      final savedStep = (draft['stepIndex'] as num?)?.round();
      if (savedStep != null) {
        _stepIndex = savedStep.clamp(0, OnboardingStep.values.length - 1);
      }
      final savedGoalType = draft['goalType'] as String?;
      if (savedGoalType != null && savedGoalType.isNotEmpty) {
        _goalType = savedGoalType;
      }
      final savedSex = sexIdFromBackend(draft['sex'] as String?);
      if (savedSex.isNotEmpty) _sex = savedSex;

      final savedLevel = experienceIdFromBackend(
        draft['experienceLevel'] as String?,
      );
      if (savedLevel.isNotEmpty) _experienceLevel = savedLevel;

      final savedAge = (draft['age'] as num?)?.round();
      if (savedAge != null) _age = savedAge.clamp(16, 80);

      final savedHeightUnit = draft['heightUnit'] as String?;
      if (savedHeightUnit == 'cm' || savedHeightUnit == 'ft') {
        _heightUnit = savedHeightUnit!;
      }
      final savedHeightCm = (draft['heightCm'] as num?)?.round();
      if (savedHeightCm != null) _heightCm = savedHeightCm.clamp(120, 230);
      final savedHeightFeet = (draft['heightFeet'] as num?)?.round();
      if (savedHeightFeet != null) _heightFeet = savedHeightFeet.clamp(4, 7);
      final savedHeightInches = (draft['heightInches'] as num?)?.round();
      if (savedHeightInches != null) {
        _heightInches = savedHeightInches.clamp(0, 11);
      }
      final clampedTotalInches = ((_heightFeet * 12) + _heightInches).clamp(
        48,
        90,
      );
      _heightFeet = clampedTotalInches ~/ 12;
      _heightInches = clampedTotalInches % 12;

      final savedWeightUnit = draft['weightUnit'] as String?;
      if (savedWeightUnit == 'kg' || savedWeightUnit == 'lb') {
        _weightUnit = savedWeightUnit!;
      }
      final savedWeight = (draft['bodyWeight'] as num?)?.round();
      if (savedWeight != null) {
        _bodyWeight = savedWeight.clamp(_weightMin, _weightMax);
      }

      final savedGymStory = draft['gymStory'] as String?;
      if (savedGymStory != null) {
        _gymStoryController.text = savedGymStory;
      }

      if (draft['equipment'] is List) {
        _equipment
          ..clear()
          ..addAll((draft['equipment'] as List).whereType<String>());
      }
      if (draft['exercisePreferences'] is List) {
        _exercisePreferences
          ..clear()
          ..addAll((draft['exercisePreferences'] as List).whereType<String>());
      }

      final savedTheme = draft['themePreference'] as String?;
      if (savedTheme != null && savedTheme.isNotEmpty) {
        _themePreference = themeModeFromBackend(savedTheme);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onThemePreview(_themePreference);
        });
      }

      if (draft['allowTracking'] is bool) {
        _allowTracking = draft['allowTracking'] as bool;
      }
      if (draft['allowFriendRequests'] is bool) {
        _allowFriendRequests = draft['allowFriendRequests'] as bool;
      }
      if (draft['allowWorkoutSharing'] is bool) {
        _allowWorkoutSharing = draft['allowWorkoutSharing'] as bool;
      }
      if (draft['remindersEnabled'] is bool) {
        _remindersEnabled = draft['remindersEnabled'] as bool;
      }
      final savedLead = (draft['reminderLeadTime'] as num?)?.round();
      if (savedLead != null && const [15, 30, 60].contains(savedLead)) {
        _reminderLeadTime = savedLead;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gymStoryController.dispose();
    super.dispose();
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
    unawaited(_persistDraft());
  }

  void _setImperialTotalInches(int totalInches) {
    final clamped = totalInches.clamp(48, 90);
    setState(() {
      _heightFeet = clamped ~/ 12;
      _heightInches = clamped % 12;
      _heightCm = cmFromFeetAndInches(
        _heightFeet,
        _heightInches,
      ).round().clamp(120, 230);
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
    unawaited(_persistDraft());
  }

  void _appendStoryChip(String sentence) {
    final current = _gymStoryController.text.trim();
    final index = current.indexOf(sentence);
    final added = index < 0;
    final String next;
    if (added) {
      next = current.isEmpty ? sentence : '$current $sentence';
    } else {
      final before = current.substring(0, index).trimRight();
      final after = current.substring(index + sentence.length).trimLeft();
      next = [before, after].where((part) => part.isNotEmpty).join(' ');
    }
    if (next.length > 1500) return;
    setState(() {
      _gymStoryController.text = next;
      _gymStoryController.selection = TextSelection.collapsed(
        offset: next.length,
      );
    });
    unawaited(_persistDraft());
    if (added) unawaited(_openGymStoryEditor());
  }

  Future<void> _openGymStoryEditor() async {
    final story = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => GymStoryEditor(initialText: _gymStoryController.text),
      ),
    );
    if (!mounted || story == null) return;
    setState(() => _gymStoryController.text = story);
    unawaited(_persistDraft());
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
    if (_stepIndex > 0) {
      setState(() => _stepIndex--);
      unawaited(_persistDraft());
    }
  }

  void _keepAllPrivateAndContinue() {
    if (!_acceptNavigation()) return;
    setState(() {
      _error = null;
      _allowTracking = false;
      _allowFriendRequests = false;
      _allowWorkoutSharing = false;
      if (_isEditing) {
        _stepIndex = OnboardingStep.summary.index;
        _editStart = null;
        _editComplete = null;
      } else {
        _stepIndex = OnboardingStep.summary.index;
      }
    });
    unawaited(_persistDraft());
  }

  Future<void> _next() async {
    if (!_canContinue) return;
    if (!_acceptNavigation()) return;

    if (_step == OnboardingStep.summary) {
      await _submitOnboarding();
      return;
    }

    if (_editComplete == _stepIndex) {
      setState(() {
        _stepIndex = OnboardingStep.summary.index;
        _editStart = null;
        _editComplete = null;
      });
      unawaited(_persistDraft());
      return;
    }

    if (_stepIndex < OnboardingStep.values.length - 1) {
      setState(() {
        _error = null;
        _stepIndex++;
      });
      unawaited(_persistDraft());
    }
  }

  Map<String, Object?> _buildOnboardingPayload() {
    final trimmedStory = _gymStoryController.text.trim();
    final goalOption = _selectedGoalOption;
    return {
      'displayName': _displayName,
      'age': _age,
      if (_sex.isNotEmpty) 'sex': _sex,
      'heightCm': _heightCmToSave,
      'weightKg': _weightKgToSave,
      if (_experienceLevel.isNotEmpty)
        'experienceLevel': experienceLevelForId(_experienceLevel),
      'primaryGoal': _primaryGoalToSave,
      'primaryGoalType': goalOption.apiType,
      'preferredTrainingStyles': trainingStylesBackendValue(
        _exercisePreferences,
      ),
      'availableEquipment': equipmentBackendValue(_equipment),
      'themePreference': themeModeToBackend(_themePreference),
      'workoutRemindersEnabled': _remindersEnabled,
      'defaultReminderLeadMinutes': _remindersEnabled ? _reminderLeadTime : 0,
      'displayTimezone': _displayTimezone,
      'allowTracking': _allowTracking,
      'allowFriendRequests': _allowFriendRequests,
      'allowWorkoutSharing': _allowWorkoutSharing,
      if (trimmedStory.isNotEmpty) 'gymStory': trimmedStory,
    };
  }

  Future<void> _submitOnboarding() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(profileRepositoryProvider)
          .completeOnboarding(_buildOnboardingPayload());
      final trimmedStory = _gymStoryController.text.trim();
      if (trimmedStory.isNotEmpty) {
        // Trigger private server-side AI review asynchronously without blocking
        // manual onboarding if AI is unavailable.
        unawaited(
          ref
              .read(goalsPreferencesRepositoryProvider)
              .reviewGymStory(gymStory: trimmedStory)
              .catchError((_) {}),
        );
      }
      final uid = _cacheUid;
      if (uid.isNotEmpty) {
        await ref.read(onboardingDraftStoreProvider).clear(uid);
      }
      if (!mounted) return;
      final finalProfile = {
        ...widget.initialProfile,
        ...saved,
        'onboardingCompleted': true,
        if (_sex.isNotEmpty) 'sex': _sex,
        if (_experienceLevel.isNotEmpty)
          'experienceLevel': experienceLevelForId(_experienceLevel),
        'workoutRemindersEnabled': _remindersEnabled,
        'defaultReminderLeadMinutes': _remindersEnabled ? _reminderLeadTime : 0,
        'allowTracking': _allowTracking,
        'allowFriendRequests': _allowFriendRequests,
        'allowWorkoutSharing': _allowWorkoutSharing,
      };
      setState(() => _saving = false);
      widget.onComplete(finalProfile);
    } catch (error) {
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
        return 'Server address is not configured. Start the backend API and try again.';
      }
      final status = error.response?.statusCode;
      if (status != null) {
        return 'Could not save your setup (HTTP $status). Please try again.';
      }
      return 'Could not reach the server. Check your connection and try again.';
    }
    return 'Could not save your setup. Please check your connection and try again.';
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
                            12 * s,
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
    final canGoBack = _stepIndex > 0 || _isEditing;
    final total = OnboardingStep.values.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 10 * s, 18 * s, 6 * s),
      child: Row(
        children: [
          SizedBox(
            width: 48 * s,
            height: 48 * s,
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
          SizedBox(width: 6 * s),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'STEP ${_stepIndex + 1} OF $total',
                  style: GymTypography.display(
                    color: colors.muted,
                    fontSize: 10 * s,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4 * s,
                  ),
                ),
                SizedBox(height: 5 * s),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3 * s),
                  child: LinearProgressIndicator(
                    value: (_stepIndex + 1) / total,
                    minHeight: 4 * s,
                    backgroundColor: colors.hairline,
                    valueColor: AlwaysStoppedAnimation(colors.accent),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 6 * s),
          IconButton(
            key: const ValueKey('onboarding-theme-toggle'),
            onPressed: _saving
                ? null
                : () {
                    final next = _themePreference == ThemeMode.light
                        ? ThemeMode.dark
                        : ThemeMode.light;
                    setState(() => _themePreference = next);
                    widget.onThemePreview(next);
                    unawaited(_persistDraft());
                  },
            tooltip: _themePreference == ThemeMode.light
                ? 'Switch to dark theme'
                : 'Switch to light theme',
            icon: Icon(
              _themePreference == ThemeMode.light
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              color: colors.text,
              size: 21 * s,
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
          if (_step == OnboardingStep.privacy) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: _isEditing ? 'SAVE CHANGES' : 'CONTINUE',
              isLoading: _saving,
              onPressed: _next,
              scale: s,
            ),
            SizedBox(height: 4 * s),
            TextButton(
              key: const ValueKey('onboarding-keep-all-private'),
              onPressed: _saving ? null : _keepAllPrivateAndContinue,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(
                'Keep All Private',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 13 * s,
                ),
              ),
            ),
          ] else if ((_step == OnboardingStep.gymStory ||
                  _step == OnboardingStep.trainingStyles) &&
              !_isEditing &&
              _isOptionalStepEmpty)
            OnboardingOutlineButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: 'SKIP FOR NOW',
              onPressed: _saving ? null : _next,
              scale: s,
            )
          else
            AuthPrimaryButton(
              buttonKey: _step == OnboardingStep.summary
                  ? const ValueKey('onboarding-finish')
                  : const ValueKey('onboarding-continue'),
              label: _step == OnboardingStep.summary
                  ? 'FINISH SETUP'
                  : _isEditing && _stepIndex == _editComplete
                  ? 'SAVE CHANGES'
                  : _step == OnboardingStep.goal && _goalType.isNotEmpty
                  ? 'CONTINUE WITH ${_goalDisplayTitle(_goalType).toUpperCase()}'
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
    OnboardingStep.goal => _goalStep(context, s),
    OnboardingStep.body => _bodyStep(context, s),
    OnboardingStep.experienceLevel => _experienceLevelStep(context, s),
    OnboardingStep.gymStory => _gymStoryStep(context, s),
    OnboardingStep.age => _ageStep(context, s),
    OnboardingStep.equipment => _equipmentStep(context, s),
    OnboardingStep.trainingStyles => _trainingStylesStep(context, s),
    OnboardingStep.privacy => PrivacyAccessContent(
      allowTracking: _allowTracking,
      allowFriendRequests: _allowFriendRequests,
      allowWorkoutSharing: _allowWorkoutSharing,
      onAllowTrackingChanged: (v) => setState(() => _allowTracking = v),
      onAllowFriendRequestsChanged: (v) =>
          setState(() => _allowFriendRequests = v),
      onAllowWorkoutSharingChanged: (v) =>
          setState(() => _allowWorkoutSharing = v),
      scale: s,
    ),
    OnboardingStep.summary => _summaryStep(context, s),
  };

  Widget _goalStep(BuildContext context, double s) {
    final colors = context.gym;
    final choices = [
      goalTypeOptionFor('Hypertrophy'),
      goalTypeOptionFor('FatLoss'),
      goalTypeOptionFor('Strength'),
      goalTypeOptionFor('OverallFitness'),
      goalTypeOptionFor('Endurance'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Welcome, $_firstName',
          title: 'Choose your main goal',
          subtitle: 'Choose what matters most right now. You can change it later in Profile.',
          eyebrowFontSize: 14,
          scale: s,
        ),
        SizedBox(height: 18 * s),
        ...choices.map((option) {
          final selected = _goalType == option.apiType;
          return Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: SelectablePanel(
              key: ValueKey('onboarding-goal-${option.apiType.toLowerCase()}'),
              selected: selected,
              scale: s,
              onTap: () {
                setState(() => _goalType = option.apiType);
                unawaited(_persistDraft());
              },
              padding: EdgeInsets.all(14 * s),
              child: Row(
                children: [
                  Container(
                    width: 44 * s,
                    height: 44 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.accent.withValues(alpha: .14)
                          : colors.fill,
                      borderRadius: BorderRadius.circular(13 * s),
                    ),
                    child: Icon(
                      option.icon,
                      color: selected ? colors.accent : colors.text,
                      size: 22 * s,
                    ),
                  ),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _goalDisplayTitle(option.apiType),
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 15 * s,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2 * s),
                        Text(
                          _goalDisplayDescription(option.apiType),
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 11.5 * s,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8 * s),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    color: selected ? colors.accent : colors.muted,
                    size: 20 * s,
                  ),
                ],
              ),
            ),
          );
        }),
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
          title: 'Your body details',
          subtitle: 'These details help us personalize the app and track your progress. You can change them anytime in Profile.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Text('BODY MAP VIEW', style: onboardingLabelStyle(context, s)),
        SizedBox(height: 8 * s),
        Row(
          children: [
            for (var i = 0; i < sexOptions.length; i++) ...[
              if (i > 0) SizedBox(width: 10 * s),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final option = sexOptions[i];
                    final selected = _sex == option.id;
                    return Semantics(
                      button: true,
                      selected: selected,
                      label: '${option.title} body map',
                      child: SelectablePanel(
                        key: ValueKey('onboarding-sex-${option.id}'),
                        selected: selected,
                        scale: s,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12 * s,
                          vertical: 12 * s,
                        ),
                        onTap: () {
                          setState(() => _sex = option.id);
                          unawaited(_persistDraft());
                        },
                        child: Column(
                          children: [
                            SizedBox(
                              height: 92 * s,
                              child: Stack(
                                children: [
                                  Center(
                                    child: SizedBox(
                                      height: 92 * s,
                                      child: MuscleMap(
                                        setsBySlug: const {},
                                        gender: option.id == 'female'
                                            ? BodyGender.female
                                            : BodyGender.male,
                                        tightBounds: true,
                                        zeroColor: selected
                                            ? colors.accent
                                            : colors.text.withValues(
                                                alpha: .55,
                                              ),
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Positioned(
                                      top: 0,
                                      right: 0,
                                      child: Icon(
                                        Icons.check_circle,
                                        color: colors.accent,
                                        size: 20 * s,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(height: 8 * s),
                            Text(
                              option.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.body(
                                color: colors.text,
                                fontSize: 14 * s,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 14 * s),
        MeasurementCard(
          label: 'Height',
          scale: s,
          trailing: InlineUnitToggle(
            values: const ['cm', 'ft'],
            selected: _heightUnit,
            onSelected: _selectHeightUnit,
            scale: s,
          ),
          child: Column(
            children: [
              _heightUnit == 'cm'
                  ? StepperValue(
                      value: '$_heightCm',
                      unit: 'cm',
                      onMinus: () {
                        setState(
                          () => _heightCm = (_heightCm - 1).clamp(120, 230),
                        );
                        unawaited(_persistDraft());
                      },
                      onPlus: () {
                        setState(
                          () => _heightCm = (_heightCm + 1).clamp(120, 230),
                        );
                        unawaited(_persistDraft());
                      },
                      scale: s,
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: _ImperialStepperBox(
                            value: _heightFeet,
                            unit: 'ft',
                            onMinus: () {
                              _setImperialTotalInches(_totalHeightInches - 12);
                              unawaited(_persistDraft());
                            },
                            onPlus: () {
                              _setImperialTotalInches(_totalHeightInches + 12);
                              unawaited(_persistDraft());
                            },
                            scale: s,
                          ),
                        ),
                        SizedBox(width: 10 * s),
                        Expanded(
                          child: _ImperialStepperBox(
                            value: _heightInches,
                            unit: 'in',
                            onMinus: () {
                              _setImperialTotalInches(_totalHeightInches - 1);
                              unawaited(_persistDraft());
                            },
                            onPlus: () {
                              _setImperialTotalInches(_totalHeightInches + 1);
                              unawaited(_persistDraft());
                            },
                            scale: s,
                          ),
                        ),
                      ],
                    ),
              SizedBox(height: 4 * s),
              Slider(
                key: const ValueKey('onboarding-height-slider'),
                value: _heightUnit == 'cm'
                    ? _heightCm.toDouble().clamp(120, 230)
                    : _totalHeightInches.toDouble().clamp(48, 90),
                min: _heightUnit == 'cm' ? 120 : 48,
                max: _heightUnit == 'cm' ? 230 : 90,
                activeColor: colors.accent,
                inactiveColor: colors.hairline,
                onChanged: (value) {
                  if (_heightUnit == 'cm') {
                    setState(() => _heightCm = value.round().clamp(120, 230));
                  } else {
                    _setImperialTotalInches(value.round());
                  }
                },
                onChangeEnd: (_) => unawaited(_persistDraft()),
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
              StepperValue(
                value: '$_bodyWeight',
                unit: _weightUnit,
                onMinus: () {
                  setState(
                    () => _bodyWeight = (_bodyWeight - 1).clamp(
                      _weightMin,
                      _weightMax,
                    ),
                  );
                  unawaited(_persistDraft());
                },
                onPlus: () {
                  setState(
                    () => _bodyWeight = (_bodyWeight + 1).clamp(
                      _weightMin,
                      _weightMax,
                    ),
                  );
                  unawaited(_persistDraft());
                },
                scale: s,
              ),
              SizedBox(height: 4 * s),
              Slider(
                key: const ValueKey('onboarding-weight-slider'),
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
                onChangeEnd: (_) => unawaited(_persistDraft()),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _experienceLevelStep(BuildContext context, double s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your level',
          title: 'Experience level',
          subtitle: 'Helps tailor training volume, program templates, and AI coaching to your current stage.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        ...experienceLevels.map(
          (option) => Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: ChoiceCard(
              key: ValueKey('onboarding-level-${option.id}'),
              option: option,
              selected: _experienceLevel == option.id,
              scale: s,
              onTap: () {
                setState(() => _experienceLevel = option.id);
                unawaited(_persistDraft());
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _gymStoryStep(BuildContext context, double s) => GymStoryStep(
    firstName: _firstName,
    story: _gymStoryController.text,
    scale: s,
    onPromptSelected: _appendStoryChip,
    onOpenEditor: _openGymStoryEditor,
  );

  Widget _ageStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StepTitle(
            eyebrow: 'About you',
            title: 'How old are you?',
            subtitle: 'Used to personalize your profile. You can update this anytime in Profile.',
            scale: s,
          ),
        ),
        SizedBox(height: 18 * s),
        Container(
          padding: EdgeInsets.all(12 * s),
          decoration: BoxDecoration(
            color: colors.green.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14 * s),
            border: Border.all(color: colors.green.withValues(alpha: .22)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: colors.green,
                size: 20 * s,
              ),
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
        SizedBox(height: 40 * s),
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
          style: onboardingLabelStyle(
            context,
            s,
          ).copyWith(letterSpacing: 2 * s),
        ),
        SizedBox(height: 24 * s),
        Slider(
          value: _age.toDouble(),
          min: 16,
          max: 80,
          divisions: 64,
          activeColor: colors.accent,
          inactiveColor: colors.hairline,
          onChanged: (value) => setState(() => _age = value.round()),
        ),
      ],
    );
  }

  Widget _equipmentStep(BuildContext context, double s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your setup',
          title: 'Available equipment',
          subtitle: 'Select everything you train with so manual and AI-assisted programs fit your space.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        Text('AVAILABLE EQUIPMENT', style: onboardingLabelStyle(context, s)),
        SizedBox(height: 8 * s),
        _choiceGrid(context, s, equipmentOptions, _equipment),
      ],
    );
  }

  Widget _trainingStylesStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Optional',
          title: 'Preferred styles',
          subtitle: 'Pick up to 3 training styles you enjoy most. You can update this anytime in Profile.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Row(
          children: [
            Expanded(
              child: Text(
                'PREFERRED STYLES',
                style: onboardingLabelStyle(context, s),
              ),
            ),
            SizedBox(width: 8 * s),
            Text(
              '${_exercisePreferences.length} / 3 selected',
              style: GymTypography.body(
                color: colors.muted,
                fontSize: 11.5 * s,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SizedBox(height: 10 * s),
        ...exercisePreferenceOptions.map((option) {
          final active = _exercisePreferences.contains(option.id);
          final disabled = !active && _exercisePreferences.length >= 3;
          return Padding(
            padding: EdgeInsets.only(bottom: 8 * s),
            child: Opacity(
              opacity: disabled ? 0.45 : 1.0,
              child: SelectablePanel(
                key: ValueKey('onboarding-style-${option.id}'),
                selected: active,
                scale: s,
                onTap: disabled
                    ? null
                    : () {
                        setState(() {
                          if (active) {
                            _exercisePreferences.remove(option.id);
                          } else {
                            _exercisePreferences.add(option.id);
                          }
                        });
                        unawaited(_persistDraft());
                      },
                padding: EdgeInsets.symmetric(
                  horizontal: 13 * s,
                  vertical: 12 * s,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38 * s,
                      height: 38 * s,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? colors.accent.withValues(alpha: .14)
                            : colors.fill,
                        borderRadius: BorderRadius.circular(11 * s),
                      ),
                      child: Icon(
                        option.icon,
                        size: 20 * s,
                        color: active ? colors.accent : colors.text,
                      ),
                    ),
                    SizedBox(width: 12 * s),
                    Expanded(
                      child: Text(
                        option.title,
                        style: GymTypography.body(
                          color: colors.text,
                          fontSize: 14 * s,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      active ? Icons.check_circle : Icons.add_circle_outline,
                      size: 19 * s,
                      color: active ? colors.accent : colors.muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _choiceGrid(
    BuildContext context,
    double s,
    List<ChoiceOption> options,
    Set<String> selected,
  ) {
    final colors = context.gym;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8 * s,
      crossAxisSpacing: 8 * s,
      childAspectRatio: 2.0,
      children: options.map((option) {
        final active = selected.contains(option.id);
        return SelectablePanel(
          key: ValueKey('onboarding-equip-${option.id}'),
          selected: active,
          scale: s,
          onTap: () => setState(
            () => active ? selected.remove(option.id) : selected.add(option.id),
          ),
          padding: EdgeInsets.symmetric(horizontal: 11 * s, vertical: 10 * s),
          child: Row(
            children: [
              Icon(
                option.icon,
                size: 19 * s,
                color: active ? colors.accent : colors.text,
              ),
              SizedBox(width: 8 * s),
              Expanded(
                child: Text(
                  option.title,
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 12 * s,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
              Icon(
                active ? Icons.check_circle : Icons.add_circle_outline,
                size: 17 * s,
                color: active ? colors.accent : colors.muted,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String get _privacySummaryText {
    final tracking = _allowTracking ? 'On' : 'Off';
    final friends = _allowFriendRequests ? 'On' : 'Off';
    final sharing = _allowWorkoutSharing ? 'On' : 'Off';
    return 'Tracking: $tracking · Friends: $friends · Sharing: $sharing';
  }

  Widget _summaryStep(BuildContext context, double s) {
    final colors = context.gym;
    final name = _displayName;
    final initials = _initialsFor(name);
    final gymStory = _gymStoryController.text.trim();
    final levelLabel = _experienceLevel.isEmpty
        ? 'Beginner'
        : experienceLevelForId(_experienceLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(15 * s),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.accent.withValues(alpha: .20), colors.card],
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
                  initials,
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
                      "YOU'RE ALL SET",
                      style: onboardingLabelStyle(
                        context,
                        s,
                      ).copyWith(color: colors.accent, fontSize: 9.5 * s),
                    ),
                    Text(
                      "$name's Profile",
                      style: GymTypography.display(
                        color: colors.text,
                        fontSize: 22 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_goalDisplayTitle(_goalType)} · $levelLabel · ${sexLabelForId(_sex)}',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 11.5 * s,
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
                label: 'Sex',
                value: sexLabelForId(_sex),
                unit: 'body map',
                onTap: () => _beginEdit(OnboardingStep.body),
                scale: s,
              ),
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: SummaryStat(
                label: 'Level',
                value: levelLabel,
                unit: 'training',
                onTap: () => _beginEdit(OnboardingStep.experienceLevel),
                scale: s,
              ),
            ),
          ],
        ),
        SizedBox(height: 8 * s),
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
                Container(
                  width: 44 * s,
                  height: 44 * s,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(13 * s),
                  ),
                  child: Icon(
                    _goalDisplayIcon(_goalType),
                    color: colors.accent,
                    size: 22 * s,
                  ),
                ),
                SizedBox(width: 12 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MAIN GOAL · ${_goalDisplayTitle(_goalType).toUpperCase()}',
                        style: onboardingLabelStyle(
                          context,
                          s,
                        ).copyWith(fontSize: 9.5 * s),
                      ),
                      Text(
                        _primaryGoalToSave,
                        style: GymTypography.body(
                          color: colors.text,
                          fontSize: 15 * s,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.edit_outlined, color: colors.muted, size: 18 * s),
              ],
            ),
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
              return _chip(context, item.title, s);
            }).toList(),
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Preferred styles',
          value: _exercisePreferences.isEmpty
              ? 'Skipped'
              : '${_exercisePreferences.length} selected',
          onEdit: () => _beginEdit(OnboardingStep.trainingStyles),
          scale: s,
          child: _exercisePreferences.isEmpty
              ? Text(
                  'Optional — tap Edit to pick up to 3 training styles.',
                  style: GymTypography.body(
                    color: colors.muted,
                    fontSize: 12 * s,
                    height: 1.35,
                  ),
                )
              : Wrap(
                  spacing: 6 * s,
                  runSpacing: 6 * s,
                  children: _exercisePreferences.map((id) {
                    final item = exercisePreferenceOptions.firstWhere(
                      (option) => option.id == id,
                    );
                    return _chip(context, item.title, s);
                  }).toList(),
                ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Coach story',
          value: gymStory.isEmpty ? 'Skipped' : 'AI review enabled',
          onEdit: () => _beginEdit(OnboardingStep.gymStory),
          scale: s,
          child: Text(
            gymStory.isEmpty
                ? 'Optional — tap Edit to share your training background for AI-personalized suggestions.'
                : gymStory,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GymTypography.body(
              color: colors.muted,
              fontSize: 12 * s,
              height: 1.35,
            ),
          ),
        ),
        SizedBox(height: 10 * s),
        SummaryPanel(
          title: 'Privacy & access',
          value: _privacySummaryText,
          onEdit: () => _beginEdit(OnboardingStep.privacy),
          scale: s,
          child: Text(
            'You can update these privacy settings anytime in Profile.',
            style: GymTypography.body(
              color: colors.muted,
              fontSize: 11.5 * s,
              height: 1.35,
            ),
          ),
        ),
        SizedBox(height: 10 * s),
        Container(
          padding: EdgeInsets.all(14 * s),
          decoration: onboardingCardDecoration(
            context,
            radius: 16 * s,
            scale: s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WORKOUT REMINDERS',
                style: onboardingLabelStyle(context, s),
              ),
              SizedBox(height: 4 * s),
              Text(
                'Default lead time when you schedule a workout. Notification access is requested when you plan a session.',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 11.5 * s,
                  height: 1.35,
                ),
              ),
              SizedBox(height: 10 * s),
              Row(
                children: [
                  for (final lead in const [0, 15, 30, 60]) ...[
                    if (lead != 0) SizedBox(width: 6 * s),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final active = lead == 0
                              ? !_remindersEnabled
                              : _remindersEnabled && _reminderLeadTime == lead;
                          return SelectablePanel(
                            key: ValueKey('onboarding-lead-$lead'),
                            selected: active,
                            scale: s,
                            padding: EdgeInsets.symmetric(
                              vertical: 8 * s,
                              horizontal: 4 * s,
                            ),
                            onTap: () {
                              setState(() {
                                if (lead == 0) {
                                  _remindersEnabled = false;
                                } else {
                                  _remindersEnabled = true;
                                  _reminderLeadTime = lead;
                                }
                              });
                              unawaited(_persistDraft());
                            },
                            child: Text(
                              lead == 0 ? 'Off' : '${lead}m',
                              textAlign: TextAlign.center,
                              style: GymTypography.body(
                                color: active ? colors.accent : colors.text,
                                fontSize: 12 * s,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 10 * s),
        Container(
          padding: EdgeInsets.all(14 * s),
          decoration: onboardingCardDecoration(
            context,
            radius: 16 * s,
            scale: s,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('APPEARANCE', style: onboardingLabelStyle(context, s)),
              SizedBox(height: 10 * s),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 16),
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 16),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.devices_outlined, size: 16),
                    label: Text('System'),
                  ),
                ],
                selected: {_themePreference},
                onSelectionChanged: (values) {
                  final next = values.first;
                  setState(() => _themePreference = next);
                  widget.onThemePreview(next);
                  unawaited(_persistDraft());
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final value = parts
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return value.isEmpty ? 'AT' : value;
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
          fontSize: 11 * s,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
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
            child: FittedBox(
              fit: BoxFit.scaleDown,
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
