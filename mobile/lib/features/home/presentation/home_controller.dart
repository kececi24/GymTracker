import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/sync/workout_sync_service.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../onboarding/data/onboarding_options.dart';
import '../../profile/data/profile_repository.dart';
import '../../progress/domain/home_summary_models.dart';
import '../../progress/domain/progress_models.dart';
import '../../progress/domain/progress_repository.dart';
import '../../workouts/data/workout_repository.dart';

enum HomeActionResult { succeeded, failed }

class HomeController extends ChangeNotifier {
  HomeController(this._progress, this._profile, this._workouts);

  final ProgressRepository _progress;
  final ProfileRepository _profile;
  final WorkoutRepository _workouts;

  HomeSummaryData? _summary;
  HomeSummaryData? get summary => _summary;
  bool _summaryUnavailable = false;
  bool get summaryUnavailable => _summaryUnavailable;
  BodyMapData? _bodyMap;
  BodyMapData? get bodyMap => _bodyMap;
  bool _bodyMapUnavailable = false;
  bool get bodyMapUnavailable => _bodyMapUnavailable;
  BodyGender _bodyGender = BodyGender.male;
  BodyGender get bodyGender => _bodyGender;
  String? _profileName;
  String? get profileName => _profileName;
  num? _profileHeightCm;
  num? get profileHeightCm => _profileHeightCm;
  num? _profileWeightKg;
  num? get profileWeightKg => _profileWeightKg;
  DateTime? _accountCreatedAtUtc;
  DateTime? get accountCreatedAtUtc => _accountCreatedAtUtc;
  int _pendingSyncCount = 0;
  int get pendingSyncCount => _pendingSyncCount;
  bool _syncing = false;
  bool _manuallySyncing = false;
  bool get syncing => _syncing || _manuallySyncing;
  String? _respondingInvitationId;
  String? get respondingInvitationId => _respondingInvitationId;

  String? _uid;
  int _accountGeneration = 0;
  int get accountGeneration => _accountGeneration;
  int _refreshGeneration = 0;
  int _queueRevision = 0;
  bool _disposed = false;

  void setAccount(String? uid) {
    if (_disposed || uid == _uid) return;
    _uid = uid;
    _accountGeneration++;
    _refreshGeneration++;
    _summary = null;
    _summaryUnavailable = false;
    _bodyMap = null;
    _bodyMapUnavailable = false;
    _bodyGender = BodyGender.male;
    _clearProfile();
    _pendingSyncCount = 0;
    _syncing = false;
    _manuallySyncing = false;
    _respondingInvitationId = null;
    notifyListeners();
    if (uid != null) unawaited(refresh());
  }

  void updateSyncState(WorkoutSyncState? previous, WorkoutSyncState next) {
    if (_disposed || _uid == null || next.activeUid != _uid) return;
    if (_pendingSyncCount != next.pendingCount || _syncing != next.isSyncing) {
      _queueRevision++;
      _pendingSyncCount = next.pendingCount;
      _syncing = next.isSyncing;
      notifyListeners();
    }
    if (previous != null && next.syncedRevision > previous.syncedRevision) {
      unawaited(refresh());
    }
  }

  Future<void> refresh() async {
    if (_disposed || _uid == null) return;
    final generation = ++_refreshGeneration;
    try {
      await _workouts.sync();
    } catch (_) {
      // A failed queue replay still allows the dashboard to load.
    }
    if (!_isCurrentRefresh(generation)) return;
    await Future.wait([
      _loadPendingSync(generation),
      _loadSummary(generation),
      _loadProfile(generation),
    ]);
  }

  Future<void> _loadPendingSync(int generation) async {
    final revision = _queueRevision;
    var count = 0;
    try {
      count = (await _workouts.pending()).length;
    } catch (_) {
      // Keep the queue banner hidden if the local queue cannot be read.
    }
    if (!_isCurrentRefresh(generation) || revision != _queueRevision) return;
    _pendingSyncCount = count;
    notifyListeners();
  }

  Future<void> _loadSummary(int generation) async {
    HomeSummaryData? summary;
    BodyMapData? bodyMap;
    try {
      summary = await _progress.homeSummary();
      bodyMap = summary.bodyMap;
    } on DioException catch (error) {
      if (!_isCurrentRefresh(generation)) return;
      if (error.response?.statusCode == 404) {
        try {
          bodyMap = await _progress.currentWeekBodyMap();
        } catch (_) {
          // Both dashboard and body map are unavailable.
        }
      }
    } catch (_) {
      // Render the unavailable state for other errors.
    }
    if (!_isCurrentRefresh(generation)) return;
    _summary = summary;
    _summaryUnavailable = summary == null;
    _bodyMap = bodyMap;
    _bodyMapUnavailable = bodyMap == null;
    notifyListeners();
  }

  Future<void> _loadProfile(int generation) async {
    try {
      final profile = await _profile.load();
      if (!_isCurrentRefresh(generation)) return;
      final name = profile['displayName'] as String?;
      final height = profile['heightCm'] as num?;
      final weight = profile['weightKg'] as num?;
      final createdAt = profile['createdAtUtc'] as String?;
      final savedSex = sexIdFromBackend(profile['sex'] as String?);
      _profileName = name;
      _profileHeightCm = height;
      _profileWeightKg = weight;
      _accountCreatedAtUtc = createdAt == null
          ? null
          : DateTime.tryParse(createdAt);
      if (savedSex.isNotEmpty) _bodyGender = bodyGenderFromBackend(savedSex);
    } catch (_) {
      if (!_isCurrentRefresh(generation)) return;
      _clearProfile();
    }
    notifyListeners();
  }

  Future<void> syncNow({ValueChanged<HomeActionResult>? onResult}) async {
    if (_disposed || _uid == null || syncing) return;
    final account = _accountGeneration;
    _manuallySyncing = true;
    notifyListeners();
    var result = HomeActionResult.succeeded;
    try {
      await _workouts.sync(manual: true);
    } catch (_) {
      result = HomeActionResult.failed;
    }
    if (!_isCurrentAccount(account)) return;
    _manuallySyncing = false;
    notifyListeners();
    onResult?.call(result);
    await refresh();
  }

  Future<void> respondToInvitation(
    String invitationId,
    String decision, {
    ValueChanged<HomeActionResult>? onResult,
  }) async {
    if (_disposed || _uid == null || _respondingInvitationId != null) return;
    final account = _accountGeneration;
    _respondingInvitationId = invitationId;
    notifyListeners();
    try {
      try {
        await _progress.respondToInvitation(invitationId, decision);
      } catch (_) {
        if (_isCurrentAccount(account)) {
          onResult?.call(HomeActionResult.failed);
        }
        return;
      }
      if (!_isCurrentAccount(account)) return;
      onResult?.call(HomeActionResult.succeeded);
      await refresh();
    } finally {
      if (_isCurrentAccount(account)) {
        _respondingInvitationId = null;
        notifyListeners();
      }
    }
  }

  Future<BodyMapData?> loadBodyMap(int account) async {
    if (!_isCurrentAccount(account)) return null;
    try {
      final data = await _progress.currentWeekBodyMap();
      return _isCurrentAccount(account) ? data : null;
    } catch (_) {
      if (!_isCurrentAccount(account)) return null;
      rethrow;
    }
  }

  void applyBodyMap(int account, BodyMapData data) {
    if (!_isCurrentAccount(account)) return;
    _bodyMap = data;
    _bodyMapUnavailable = false;
    notifyListeners();
    if (_summaryUnavailable) unawaited(refresh());
  }

  void refreshAfterMap(int account, {required bool wasUnavailable}) {
    if (_isCurrentAccount(account) &&
        wasUnavailable &&
        (_bodyMap == null || _summary == null)) {
      unawaited(refresh());
    }
  }

  void _clearProfile() {
    _profileName = null;
    _profileHeightCm = null;
    _profileWeightKg = null;
    _accountCreatedAtUtc = null;
  }

  bool _isCurrentRefresh(int generation) =>
      !_disposed && generation == _refreshGeneration;

  bool _isCurrentAccount(int generation) =>
      !_disposed && _uid != null && generation == _accountGeneration;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
