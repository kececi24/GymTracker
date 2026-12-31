import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../profile/data/goals_preferences_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../data/onboarding_draft_store.dart';
import '../data/onboarding_options.dart';
import '../domain/onboarding_state.dart';

/// Formats an onboarding submission error into a user-facing message.
String describeOnboardingSaveError(Object error) {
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

/// Flow controller for [OnboardingScreen].
///
/// Owns [OnboardingState] transitions, edit-from-summary navigation, local
/// draft persistence, and backend submission via Riverpod-provided repositories.
class OnboardingController extends ChangeNotifier {
  OnboardingController({
    required OnboardingState initialState,
    required this._draftStore,
    required this._profileRepository,
    required this._goalsPreferencesRepository,
    required this._onThemePreview,
    this.readDeviceTimezone,
    this._useFrameNavigationLock = true,
  }) : _state = initialState;

  OnboardingState _state;
  final OnboardingDraftStore _draftStore;
  final ProfileRepository _profileRepository;
  final GoalsPreferencesRepository _goalsPreferencesRepository;
  final ValueChanged<ThemeMode> _onThemePreview;
  final Future<String?> Function()? readDeviceTimezone;
  final bool _useFrameNavigationLock;

  bool _navigationLocked = false;
  bool _disposed = false;
  int _navigationDirection = 1;

  OnboardingState get state => _state;
  int get navigationDirection => _navigationDirection;

  void _update(OnboardingState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  Future<void> persistDraft() async {
    final uid = _state.cacheUid;
    if (uid.isEmpty) return;
    await _draftStore.save(uid, _state.toDraftJson());
  }

  Future<void> restoreDraft() async {
    final uid = _state.cacheUid;
    if (uid.isEmpty) return;
    final draft = await _draftStore.load(uid);
    if (draft == null || _disposed) return;

    final restored = _state.applyDraft(draft);
    _update(restored.state);

    final restoredTheme = restored.restoredTheme;
    if (restoredTheme != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) _onThemePreview(restoredTheme);
      });
    }
  }

  /// Resolves the device's IANA timezone so first-time users outside UTC submit
  /// their real timezone rather than falling back to `UTC`.
  Future<void> syncDeviceTimezone() async {
    final reader = readDeviceTimezone;
    if (reader == null) return;
    try {
      final tz = (await reader())?.trim();
      if (_disposed || tz == null || tz.isEmpty) return;
      if (_state.deviceTimezone != tz) {
        _update(_state.copyWith(deviceTimezone: tz));
      }
    } catch (_) {
      // Fall back cleanly to profile/UTC if platform lookup is unavailable.
    }
  }

  void selectGoal(String apiType) {
    _update(_state.copyWith(goalType: apiType));
    unawaited(persistDraft());
  }

  void selectSex(String sexId) {
    _update(_state.copyWith(sex: sexId));
    unawaited(persistDraft());
  }

  void selectHeightUnit(String unit) {
    if (unit == _state.heightUnit) return;
    if (unit == 'ft') {
      final (ft, inches) = feetAndInchesFromCm(_state.heightCm);
      _update(
        _state.copyWith(
          heightFeet: ft.clamp(4, 7),
          heightInches: inches.clamp(0, 11),
          heightUnit: unit,
        ),
      );
    } else {
      _update(
        _state.copyWith(
          heightCm: cmFromFeetAndInches(
            _state.heightFeet,
            _state.heightInches,
          ).round().clamp(120, 230),
          heightUnit: unit,
        ),
      );
    }
    unawaited(persistDraft());
  }

  void setHeightCm(int cm, {bool persist = false}) {
    _update(_state.copyWith(heightCm: cm.clamp(120, 230)));
    if (persist) unawaited(persistDraft());
  }

  void setImperialTotalInches(int totalInches, {bool persist = false}) {
    final clamped = totalInches.clamp(48, 90);
    final feet = clamped ~/ 12;
    final inches = clamped % 12;
    final cm = cmFromFeetAndInches(feet, inches).round().clamp(120, 230);
    _update(
      _state.copyWith(heightFeet: feet, heightInches: inches, heightCm: cm),
    );
    if (persist) unawaited(persistDraft());
  }

  void selectWeightUnit(String unit) {
    if (unit == _state.weightUnit) return;
    final converted = unit == 'lb'
        ? lbFromKg(_state.bodyWeight.toDouble()).clamp(77, 550)
        : kgFromLb(_state.bodyWeight).round().clamp(35, 250);
    _update(_state.copyWith(bodyWeight: converted, weightUnit: unit));
    unawaited(persistDraft());
  }

  void setBodyWeight(int weight, {bool persist = false}) {
    _update(
      _state.copyWith(
        bodyWeight: weight.clamp(_state.weightMin, _state.weightMax),
      ),
    );
    if (persist) unawaited(persistDraft());
  }

  void selectExperienceLevel(String levelId) {
    _update(_state.copyWith(experienceLevel: levelId));
    unawaited(persistDraft());
  }

  /// Toggles a quick-prompt sentence inside the gym story.
  ///
  /// Returns `true` when the sentence was added, or `false` when it was removed
  /// or ignored (e.g., while saving or exceeding the 1500-character limit).
  bool toggleStoryPrompt(String sentence) {
    if (_state.saving) return false;
    final current = _state.gymStory.trim();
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
    if (next.length > 1500) return false;
    _update(_state.copyWith(gymStory: next));
    unawaited(persistDraft());
    return added;
  }

  void setGymStory(String story) {
    if (_state.saving) return;
    _update(_state.copyWith(gymStory: story));
    unawaited(persistDraft());
  }

  void setAge(int age) {
    _update(_state.copyWith(age: age.clamp(16, 80)));
    unawaited(persistDraft());
  }

  void toggleEquipment(String equipmentId) {
    final next = Set<String>.from(_state.equipment);
    if (!next.remove(equipmentId)) {
      next.add(equipmentId);
    }
    _update(_state.copyWith(equipment: next));
    unawaited(persistDraft());
  }

  void toggleTrainingStyle(String styleId) {
    final active = _state.exercisePreferences.contains(styleId);
    if (!active &&
        _state.exercisePreferences.length >= maxOnboardingTrainingStyles) {
      return;
    }
    final next = Set<String>.from(_state.exercisePreferences);
    if (active) {
      next.remove(styleId);
    } else {
      next.add(styleId);
    }
    _update(_state.copyWith(exercisePreferences: next));
    unawaited(persistDraft());
  }

  void setReminderLead(int leadMinutes) {
    if (leadMinutes == 0) {
      _update(_state.copyWith(remindersEnabled: false));
    } else {
      _update(
        _state.copyWith(remindersEnabled: true, reminderLeadTime: leadMinutes),
      );
    }
    unawaited(persistDraft());
  }

  void toggleThemeFromTopBar() {
    final next = _state.themePreference == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    setThemePreference(next);
  }

  void setThemePreference(ThemeMode mode) {
    _update(_state.copyWith(themePreference: mode));
    _onThemePreview(mode);
    unawaited(persistDraft());
  }

  bool _acceptNavigation() {
    if (_navigationLocked || _state.saving) return false;
    if (_useFrameNavigationLock) {
      _navigationLocked = true;
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigationLocked = false;
      });
    }
    return true;
  }

  void beginEdit(OnboardingStep start, [OnboardingStep? complete]) {
    if (!_acceptNavigation()) return;
    _navigationDirection = -1;
    _update(
      _state.copyWith(
        clearError: true,
        editStart: start.index,
        editComplete: (complete ?? start).index,
        stepIndex: start.index,
      ),
    );
  }

  void back() {
    if (!_acceptNavigation()) return;
    _navigationDirection = -1;
    if (_state.isEditing && _state.stepIndex == _state.editStart) {
      _update(
        _state.copyWith(
          clearError: true,
          stepIndex: OnboardingStep.values.length - 1,
          clearEdit: true,
        ),
      );
      return;
    }
    if (_state.stepIndex > 0) {
      _update(
        _state.copyWith(clearError: true, stepIndex: _state.stepIndex - 1),
      );
      unawaited(persistDraft());
      return;
    }
    if (_state.error != null) {
      _update(_state.copyWith(clearError: true));
    }
  }

  Future<void> next({
    required ValueChanged<Map<String, dynamic>> onComplete,
  }) async {
    if (!_state.canContinue) return;
    if (!_acceptNavigation()) return;
    _navigationDirection = 1;

    if (_state.step == OnboardingStep.gymStory) {
      await submit(onComplete: onComplete);
      return;
    }

    if (_state.editComplete == _state.stepIndex) {
      _update(
        _state.copyWith(
          stepIndex: OnboardingStep.values.length - 1,
          clearEdit: true,
        ),
      );
      unawaited(persistDraft());
      return;
    }

    if (_state.stepIndex < OnboardingStep.values.length - 1) {
      _update(
        _state.copyWith(clearError: true, stepIndex: _state.stepIndex + 1),
      );
      unawaited(persistDraft());
    }
  }

  /// Skips an optional step (Training Styles or AI Coach Story).
  /// Skipping the final Coach Story step submits onboarding without `gymStory`
  /// and does not trigger AI story review, even if text was typed or restored.
  Future<void> skipStep({
    required ValueChanged<Map<String, dynamic>> onComplete,
  }) async {
    if (!_acceptNavigation()) return;
    _navigationDirection = 1;

    if (_state.step == OnboardingStep.gymStory) {
      await submit(onComplete: onComplete, includeGymStory: false);
      return;
    }

    if (_state.stepIndex < OnboardingStep.values.length - 1) {
      _update(
        _state.copyWith(clearError: true, stepIndex: _state.stepIndex + 1),
      );
      unawaited(persistDraft());
    }
  }

  Future<void> submit({
    required ValueChanged<Map<String, dynamic>> onComplete,
    bool includeGymStory = true,
  }) async {
    if (_state.saving) return;
    // Capture one immutable submission snapshot before awaiting so the saved
    // profile payload and async AI story review can never diverge.
    final submission = _state;
    final payload = submission.toOnboardingPayload(
      includeGymStory: includeGymStory,
    );
    final submittedStory = includeGymStory ? submission.gymStory.trim() : '';

    _update(_state.copyWith(saving: true, clearError: true));
    try {
      final saved = await _profileRepository.completeOnboarding(payload);
      if (submittedStory.isNotEmpty) {
        // Trigger private server-side AI review asynchronously without blocking
        // manual onboarding if AI is unavailable.
        unawaited(
          _goalsPreferencesRepository
              .reviewGymStory(gymStory: submittedStory)
              .catchError((_) {}),
        );
      }
      final uid = submission.cacheUid;
      if (uid.isNotEmpty) {
        await _draftStore.clear(uid);
      }
      if (_disposed) return;
      final finalProfile = submission.buildCompletedProfile(saved);
      _update(_state.copyWith(saving: false));
      onComplete(finalProfile);
    } catch (error) {
      if (_disposed) return;
      _update(
        _state.copyWith(
          saving: false,
          error: describeOnboardingSaveError(error),
        ),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
