import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/media/avatar_webp_encoder.dart';
import '../../../core/notifications/device_push_service.dart';
import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../auth/widgets/auth_widgets.dart';
import '../../goals_preferences/goals_preferences_repository.dart';
import '../../goals_preferences/privacy_access_scene.dart';
import '../../profile/profile_repository.dart';
import '../data/onboarding_draft_store.dart';
import '../data/onboarding_options.dart';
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
  final _imagePicker = ImagePicker();
  final _goalTitleController = TextEditingController();
  final _goalTargetController = TextEditingController();
  final _gymStoryController = TextEditingController();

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

  String _goalType = '';
  bool _goalTextCustomized = false;
  final Set<String> _equipment = <String>{};
  final Set<String> _exercisePreferences = <String>{};
  late ThemeMode _themePreference;

  Uint8List? _avatarBytes;
  String? _avatarBase64;

  bool _allowTracking = false;
  bool _allowFriendRequests = true;
  bool _allowWorkoutSharing = false;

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
    OnboardingStep.goal => _goalType.isNotEmpty,
    OnboardingStep.equipment => _equipment.isNotEmpty,
    OnboardingStep.gymStory =>
      _goalTitleController.text.trim().isNotEmpty &&
          _goalTitleController.text.trim().length <= 64 &&
          _gymStoryController.text.trim().length <= 1500,
    _ => true,
  };

  @override
  void initState() {
    super.initState();
    final initialAge = (widget.initialProfile['age'] as num?)?.round();
    _age = initialAge != null ? initialAge.clamp(16, 80) : 25;

    final initialHeightCm = (widget.initialProfile['heightCm'] as num?)
        ?.round();
    _heightCm = initialHeightCm != null ? initialHeightCm.clamp(120, 230) : 175;
    final (ft, inches) = feetAndInchesFromCm(_heightCm);
    _heightFeet = ft.clamp(4, 7);
    _heightInches = inches.clamp(0, 11);
    _heightUnit = 'cm';

    final initialWeightKg =
        (widget.initialProfile['weightKg'] as num?)?.toDouble() ?? 75.0;
    _weightUnit = 'kg';
    _bodyWeight = initialWeightKg.round().clamp(35, 250);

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
      _goalType = 'Strength';
      _goalTitleController.text = existingGoal;
      _goalTextCustomized = true;
    }

    final existingStory = (widget.initialProfile['gymStory'] as String? ?? '')
        .trim();
    if (existingStory.isNotEmpty) {
      _gymStoryController.text = existingStory;
    }

    final existingAvatar = widget.initialProfile['avatarData'] as String?;
    if (existingAvatar != null && existingAvatar.trim().isNotEmpty) {
      try {
        _avatarBytes = base64Decode(existingAvatar);
        _avatarBase64 = existingAvatar;
      } catch (_) {
        // Ignore malformed initial avatar data.
      }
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
    'age': _age,
    'heightUnit': _heightUnit,
    'heightCm': _heightCm,
    'heightFeet': _heightFeet,
    'heightInches': _heightInches,
    'weightUnit': _weightUnit,
    'bodyWeight': _bodyWeight,
    'goalType': _goalType,
    'goalTitle': _goalTitleController.text,
    'goalTextCustomized': _goalTextCustomized,
    'goalTarget': _goalTargetController.text,
    'gymStory': _gymStoryController.text,
    'equipment': _equipment.toList(),
    'exercisePreferences': _exercisePreferences.toList(),
    'themePreference': themeModeToBackend(_themePreference),
    'avatarBase64': _avatarBase64,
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

      final savedWeightUnit = draft['weightUnit'] as String?;
      if (savedWeightUnit == 'kg' || savedWeightUnit == 'lb') {
        _weightUnit = savedWeightUnit!;
      }
      final savedWeight = (draft['bodyWeight'] as num?)?.round();
      if (savedWeight != null) {
        _bodyWeight = savedWeight.clamp(_weightMin, _weightMax);
      }

      final savedGoalType = draft['goalType'] as String?;
      if (savedGoalType != null) _goalType = savedGoalType;
      final savedGoalTitle = draft['goalTitle'] as String?;
      if (savedGoalTitle != null) _goalTitleController.text = savedGoalTitle;
      if (draft['goalTextCustomized'] is bool) {
        _goalTextCustomized = draft['goalTextCustomized'] as bool;
      }
      final savedGoalTarget = draft['goalTarget'] as String?;
      if (savedGoalTarget != null) {
        _goalTargetController.text = savedGoalTarget;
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

      final savedAvatar = draft['avatarBase64'] as String?;
      if (savedAvatar != null && savedAvatar.isNotEmpty) {
        try {
          _avatarBytes = base64Decode(savedAvatar);
          _avatarBase64 = savedAvatar;
        } catch (_) {
          // Ignore malformed cached avatar.
        }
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
    _goalTitleController.dispose();
    _goalTargetController.dispose();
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

  void _selectGoalType(GoalTypeOption option) {
    setState(() {
      _goalType = option.apiType;
      if (!_goalTextCustomized || _goalTitleController.text.trim().isEmpty) {
        _goalTitleController.text = option.defaultTemplate;
        _goalTextCustomized = false;
      }
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      final bytes = await AvatarWebpEncoder.compressToWebp(rawBytes);
      if (bytes.length > 1000000) {
        if (mounted) {
          setState(() => _error = 'Please choose an image smaller than 1 MB.');
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _avatarBytes = bytes;
        _avatarBase64 = base64Encode(bytes);
        _error = null;
      });
      unawaited(_persistDraft());
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not read that photo. You can skip for now.',
        );
      }
    }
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
    if (_step == OnboardingStep.privacy) {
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

    if (_step == OnboardingStep.privacy) {
      await _submitPrivacy(
        tracking: _allowTracking,
        friends: _allowFriendRequests,
        sharing: _allowWorkoutSharing,
      );
      return;
    }

    if (_step == OnboardingStep.notifications) {
      await _submitNotificationsAndFinish(skipped: !_remindersEnabled);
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
    final existingExperience =
        (widget.initialProfile['experienceLevel'] as String? ?? '').trim();
    return {
      'displayName': _displayName,
      'age': _age,
      'heightCm': _heightCmToSave,
      'weightKg': _weightKgToSave,
      if (existingExperience.isNotEmpty) 'experienceLevel': existingExperience,
      'primaryGoal': _goalTitleController.text.trim(),
      'primaryGoalType': _goalType.isEmpty ? 'Strength' : _goalType,
      'primaryGoalTargetMetric': _goalTargetController.text.trim().isEmpty
          ? null
          : _goalTargetController.text.trim(),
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
      if (_avatarBase64 != null) 'avatarData': _avatarBase64,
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
      if (!mounted) return;
      setState(() {
        _savedProfile = saved;
        _saving = false;
        _stepIndex = OnboardingStep.privacy.index;
      });
      unawaited(_persistDraft());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _describeSaveError(error);
      });
    }
  }

  Future<void> _submitPrivacy({
    required bool tracking,
    required bool friends,
    required bool sharing,
  }) async {
    setState(() {
      _saving = true;
      _error = null;
      _allowTracking = tracking;
      _allowFriendRequests = friends;
      _allowWorkoutSharing = sharing;
    });
    try {
      await ref.read(goalsPreferencesRepositoryProvider).updatePreferences({
        'allowTracking': tracking,
        'allowFriendRequests': friends,
        'allowWorkoutSharing': sharing,
      });
      if (!mounted) return;
      _savedProfile = {
        ...?_savedProfile,
        'allowTracking': tracking,
        'allowFriendRequests': friends,
        'allowWorkoutSharing': sharing,
      };
      setState(() {
        _saving = false;
        _stepIndex = OnboardingStep.notifications.index;
      });
      unawaited(_persistDraft());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _describeSaveError(error);
      });
    }
  }

  Future<void> _submitNotificationsAndFinish({required bool skipped}) async {
    final enabled = !skipped && _remindersEnabled;
    final leadMinutes = enabled ? _reminderLeadTime : 0;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(goalsPreferencesRepositoryProvider).updatePreferences({
        'workoutRemindersEnabled': enabled,
        'defaultReminderLeadMinutes': leadMinutes,
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _describeSaveError(error);
      });
      return;
    }

    if (enabled) {
      try {
        await ref.read(devicePushServiceProvider).registerReminders();
      } catch (_) {
        // Best-effort OS push registration; saved preference still applies.
      }
    }

    final uid = _cacheUid;
    if (uid.isNotEmpty) {
      await ref.read(onboardingDraftStoreProvider).clear(uid);
    }
    if (!mounted) return;
    final finalProfile = {
      ...widget.initialProfile,
      ...?_savedProfile,
      'onboardingCompleted': true,
      'workoutRemindersEnabled': enabled,
      'defaultReminderLeadMinutes': leadMinutes,
      'allowTracking': _allowTracking,
      'allowFriendRequests': _allowFriendRequests,
      'allowWorkoutSharing': _allowWorkoutSharing,
      if (_avatarBase64 != null) 'avatarData': _avatarBase64,
    };
    setState(() => _saving = false);
    widget.onComplete(finalProfile);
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
                            14 * s,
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
        (_stepIndex > 0 && _step != OnboardingStep.privacy) || _isEditing;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 10 * s, 24 * s, 7 * s),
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
          SizedBox(width: 8 * s),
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
          if (_step == OnboardingStep.photo ||
              _step == OnboardingStep.trainingStyles) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-continue'),
              label: _isEditing ? 'SAVE CHANGES' : 'CONTINUE',
              isLoading: _saving,
              onPressed: _next,
              scale: s,
            ),
            if (!_isEditing) ...[
              SizedBox(height: 4 * s),
              TextButton(
                key: ValueKey(
                  _step == OnboardingStep.photo
                      ? 'onboarding-skip-photo'
                      : 'onboarding-skip-styles',
                ),
                onPressed: _saving ? null : _next,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(
                  'Skip for now',
                  style: GymTypography.body(
                    color: colors.muted,
                    fontSize: 13 * s,
                  ),
                ),
              ),
            ],
          ] else if (_step == OnboardingStep.privacy) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-save-privacy'),
              label: 'SAVE PRIVACY CHOICES',
              isLoading: _saving,
              onPressed: _next,
              scale: s,
            ),
            SizedBox(height: 4 * s),
            TextButton(
              key: const ValueKey('onboarding-keep-all-private'),
              onPressed: _saving
                  ? null
                  : () => _submitPrivacy(
                      tracking: false,
                      friends: false,
                      sharing: false,
                    ),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(
                'Keep All Private',
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 13 * s,
                ),
              ),
            ),
          ] else if (_step == OnboardingStep.notifications) ...[
            AuthPrimaryButton(
              buttonKey: const ValueKey('onboarding-enable-notifications'),
              label: _remindersEnabled
                  ? 'ENABLE NOTIFICATIONS'
                  : 'FINISH SETUP',
              isLoading: _saving,
              onPressed: _next,
              scale: s,
            ),
            SizedBox(height: 4 * s),
            TextButton(
              key: const ValueKey('onboarding-skip-reminders'),
              onPressed: _saving
                  ? null
                  : () => _submitNotificationsAndFinish(skipped: true),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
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
    OnboardingStep.goal => _goalStep(context, s),
    OnboardingStep.equipment => _equipmentStep(context, s),
    OnboardingStep.trainingStyles => _trainingStylesStep(context, s),
    OnboardingStep.photo => _photoStep(context, s),
    OnboardingStep.gymStory => _gymStoryStep(context, s),
    OnboardingStep.summary => _summaryStep(context, s),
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
    OnboardingStep.notifications => _notificationsStep(context, s),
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
                'Used to personalize your profile. You can update this anytime in Profile.',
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

  Widget _bodyStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Body basics',
          title: 'Your height and weight',
          subtitle:
              'Personalizes your progress baseline. You can update both anytime in Profile.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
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
                          () =>
                              _heightInches = (_heightInches - 1).clamp(0, 11),
                        ),
                        onPlus: () => setState(
                          () =>
                              _heightInches = (_heightInches + 1).clamp(0, 11),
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
                      fontSize: 44 * s,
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

  Widget _goalStep(BuildContext context, double s) {
    final colors = context.gym;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your direction',
          title: 'Choose your main goal',
          subtitle:
              'Pick one of the three training tracks. You can refine the goal wording before finishing.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        ...goalTypeOptions.map((option) {
          final selected = _goalType == option.apiType;
          return Padding(
            padding: EdgeInsets.only(bottom: 10 * s),
            child: SelectablePanel(
              key: ValueKey('onboarding-goal-${option.apiType.toLowerCase()}'),
              selected: selected,
              scale: s,
              onTap: () => _selectGoalType(option),
              padding: EdgeInsets.all(13 * s),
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
                          option.title,
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 14.5 * s,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2 * s),
                        Text(
                          option.description,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 11.5 * s,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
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

  Widget _equipmentStep(BuildContext context, double s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your setup',
          title: 'Available equipment',
          subtitle:
              'Select everything you train with so manual and AI-assisted programs fit your space.',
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
          subtitle:
              'Pick up to 3 training styles you enjoy most. You can update this anytime in Profile.',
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

  Widget _gymStoryStep(BuildContext context, double s) {
    final colors = context.gym;
    final selectedOption = goalTypeOptionFor(
      _goalType.isEmpty ? 'Strength' : _goalType,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Personalize',
          title: 'Goal & gym history',
          subtitle:
              'Fine-tune your goal statement and optionally share your training story for AI-personalized progress.',
          scale: s,
        ),
        SizedBox(height: 16 * s),
        Text(
          'GOAL TEMPLATE (${selectedOption.title.toUpperCase()})',
          style: onboardingLabelStyle(context, s),
        ),
        SizedBox(height: 8 * s),
        TextField(
          key: const ValueKey('onboarding-goal-title'),
          controller: _goalTitleController,
          maxLength: 64,
          onChanged: (_) => setState(() => _goalTextCustomized = true),
          decoration: const InputDecoration(
            labelText: 'Goal text',
            hintText: 'Customize your goal statement',
          ),
        ),
        SizedBox(height: 4 * s),
        TextField(
          key: const ValueKey('onboarding-goal-target'),
          controller: _goalTargetController,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: 'Target milestone (optional)',
            hintText: selectedOption.targetHint,
          ),
        ),
        SizedBox(height: 14 * s),
        Text(
          'YOUR GYM HISTORY (OPTIONAL)',
          style: onboardingLabelStyle(context, s),
        ),
        SizedBox(height: 8 * s),
        Container(
          padding: EdgeInsets.all(12 * s),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14 * s),
            border: Border.all(color: colors.accent.withValues(alpha: .22)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                color: colors.accent,
                size: 19 * s,
              ),
              SizedBox(width: 9 * s),
              Expanded(
                child: Text(
                  'If you want to write your gym history, our AI will privately review it to build specialized progress and coaching for you.',
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 12 * s,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10 * s),
        TextField(
          key: const ValueKey('onboarding-gym-story'),
          controller: _gymStoryController,
          maxLength: 1500,
          minLines: 4,
          maxLines: 7,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Your gym history (optional)',
            hintText:
                'e.g. Trained 3x/week for a year, returning after a break, shoulder mobility focus...',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }

  Widget _photoStep(BuildContext context, double s) {
    final colors = context.gym;
    final initials = _initialsFor(_displayName);
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StepTitle(
            eyebrow: 'Optional',
            title: 'Add a profile photo',
            subtitle:
                'Personalize your profile card. You can skip now or update it anytime later.',
            scale: s,
          ),
        ),
        SizedBox(height: 28 * s),
        Container(
          width: 124 * s,
          height: 124 * s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.accent.withValues(alpha: .14),
            border: Border.all(color: colors.accent, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: _avatarBytes != null
              ? Image.memory(
                  _avatarBytes!,
                  fit: BoxFit.cover,
                  width: 124 * s,
                  height: 124 * s,
                )
              : Text(
                  initials,
                  style: GymTypography.display(
                    color: colors.accent,
                    fontSize: 38 * s,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
        SizedBox(height: 24 * s),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('onboarding-pick-gallery'),
                onPressed: () => _pickPhoto(ImageSource.gallery),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 50),
                ),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Gallery'),
              ),
            ),
            SizedBox(width: 10 * s),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('onboarding-pick-camera'),
                onPressed: () => _pickPhoto(ImageSource.camera),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 50),
                ),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Camera'),
              ),
            ),
          ],
        ),
        if (_avatarBytes != null) ...[
          SizedBox(height: 10 * s),
          TextButton.icon(
            onPressed: () => setState(() {
              _avatarBytes = null;
              _avatarBase64 = null;
            }),
            icon: Icon(Icons.delete_outline, color: colors.muted, size: 18 * s),
            label: Text(
              'Remove photo',
              style: GymTypography.body(color: colors.muted, fontSize: 13 * s),
            ),
          ),
        ],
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

  Widget _summaryStep(BuildContext context, double s) {
    final colors = context.gym;
    final name = _displayName;
    final goalOption = goalTypeOptionFor(
      _goalType.isEmpty ? 'Strength' : _goalType,
    );
    final initials = _initialsFor(name);
    final gymStory = _gymStoryController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _beginEdit(OnboardingStep.photo),
          borderRadius: BorderRadius.circular(20 * s),
          child: Container(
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
                  radius: 28 * s,
                  backgroundColor: colors.accent,
                  backgroundImage: _avatarBytes != null
                      ? MemoryImage(_avatarBytes!)
                      : null,
                  child: _avatarBytes == null
                      ? Text(
                          initials,
                          style: GymTypography.display(
                            color: colors.onAccent,
                            fontSize: 17 * s,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
                SizedBox(width: 12 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'YOUR PLAN IS READY',
                        style: onboardingLabelStyle(
                          context,
                          s,
                        ).copyWith(color: colors.accent, fontSize: 9.5 * s),
                      ),
                      Text(
                        "$name's Setup",
                        style: GymTypography.display(
                          color: colors.text,
                          fontSize: 22 * s,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${goalOption.title} track',
                        style: GymTypography.body(
                          color: colors.muted,
                          fontSize: 11.5 * s,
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
          onTap: () => _beginEdit(OnboardingStep.gymStory),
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
                    goalOption.icon,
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
                        'MAIN GOAL · ${goalOption.title.toUpperCase()}',
                        style: onboardingLabelStyle(
                          context,
                          s,
                        ).copyWith(fontSize: 9.5 * s),
                      ),
                      Text(
                        _goalTitleController.text.trim().isEmpty
                            ? goalOption.defaultTemplate
                            : _goalTitleController.text.trim(),
                        style: GymTypography.body(
                          color: colors.text,
                          fontSize: 15 * s,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (_goalTargetController.text.trim().isNotEmpty)
                        Text(
                          _goalTargetController.text.trim(),
                          style: GymTypography.body(
                            color: colors.accent,
                            fontSize: 11.5 * s,
                            fontWeight: FontWeight.w600,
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
          title: 'Gym history',
          value: gymStory.isEmpty ? 'Skipped' : 'AI review enabled',
          onEdit: () => _beginEdit(OnboardingStep.gymStory),
          scale: s,
          child: Text(
            gymStory.isEmpty
                ? 'Optional — tap Edit to share your training background for AI-personalized guidance.'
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
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _notificationsStep(BuildContext context, double s) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 82 * s,
            height: 82 * s,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.accent.withValues(alpha: .14),
            ),
            child: Icon(
              Icons.notifications_active_outlined,
              color: colors.accent,
              size: 38 * s,
            ),
          ),
        ),
        SizedBox(height: 16 * s),
        StepTitle(
          eyebrow: 'One last thing',
          title: 'Workout reminders',
          subtitle:
              'Choose your default reminder lead time before scheduled sessions. You can change this anytime in Profile.',
          centered: true,
          scale: s,
        ),
        SizedBox(height: 20 * s),
        SelectablePanel(
          selected: _remindersEnabled,
          scale: s,
          onTap: () => setState(() => _remindersEnabled = !_remindersEnabled),
          child: Row(
            children: [
              Container(
                width: 42 * s,
                height: 42 * s,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12 * s),
                ),
                child: Icon(
                  Icons.alarm_outlined,
                  color: colors.accent,
                  size: 21 * s,
                ),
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
                          ? 'Default lead time: $_reminderLeadTime min before'
                          : 'Reminders are turned off',
                      style: GymTypography.body(
                        color: colors.muted,
                        fontSize: 11.5 * s,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const ValueKey('onboarding-reminders-switch'),
                value: _remindersEnabled,
                activeThumbColor: colors.accent,
                onChanged: (value) => setState(() => _remindersEnabled = value),
              ),
            ],
          ),
        ),
        SizedBox(height: 20 * s),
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
                            key: ValueKey('onboarding-lead-$value'),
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
                                    fontSize: 24 * s,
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
