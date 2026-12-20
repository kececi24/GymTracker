import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sync/workout_sync_service.dart';
import '../../core/widgets/muscle_map.dart';
import '../auth/auth_controller.dart';
import '../dashboard/presentation/home_tab.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../progress/data/progress_repository.dart';
import '../progress/domain/progress_models.dart';
import '../progress/domain/home_summary_models.dart';
import '../onboarding/data/onboarding_options.dart';
import '../profile/data/profile_repository.dart';
import '../profile/presentation/unit_preference.dart';
import '../workouts/domain/training_programs.dart';
import '../workouts/data/workout_repository.dart';

extension _HomeTrainingProgram on HomeTodaySession {
  TrainingProgram toTrainingProgram({Color accent = const Color(0xFFFF3D00)}) =>
      TrainingProgram(
        id: programId ?? programVersionId ?? sessionId ?? '',
        name: programName,
        category: isScheduled ? 'Scheduled' : 'My Program',
        description: '',
        moves: exercises.map((e) => e.exerciseName).toList(),
        exerciseIds: exercises.map((e) => e.exerciseId).toList(),
        targetSets: exercises.map((e) => e.targetSets).toList(),
        targetReps: exercises.map((e) => e.targetReps).toList(),
        targetLoads: exercises.map((e) => e.targetLoadKg).toList(),
        accent: accent,
        versionId: programVersionId,
      );
}

@visibleForTesting
int calculateWorkoutStreak(List<WorkoutHistory> history, {DateTime? now}) {
  final days = {
    for (final workout in history)
      DateTime(
        workout.performedAtUtc.toLocal().year,
        workout.performedAtUtc.toLocal().month,
        workout.performedAtUtc.toLocal().day,
      ),
  };
  final localNow = (now ?? DateTime.now()).toLocal();
  var day = DateTime(localNow.year, localNow.month, localNow.day);
  if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
  var count = 0;
  while (days.contains(day)) {
    count++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return count;
}

class HomePage extends ConsumerStatefulWidget {
  const HomePage({
    this.onStartScheduled,
    this.onStartProgram,
    this.onOpenWorkouts,
    this.onOpenPlan,
    this.onOpenProgress,
    super.key,
  });

  final void Function(TrainingProgram program, String sessionId)?
  onStartScheduled;
  final ValueChanged<TrainingProgram>? onStartProgram;
  final VoidCallback? onOpenWorkouts;
  final VoidCallback? onOpenPlan;
  final VoidCallback? onOpenProgress;

  @override
  ConsumerState<HomePage> createState() => HomePageState();
}

class HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  HomeSummaryData? _summary;
  bool _summaryUnavailable = false;
  BodyMapData? _bodyMap;
  bool _bodyMapUnavailable = false;
  BodyGender _bodyGender = BodyGender.male;
  String? _profileName;
  num? _profileHeightCm;
  num? _profileWeightKg;
  DateTime? _accountCreatedAtUtc;
  int? _streak;
  int _pendingSyncCount = 0;
  bool _syncing = false;
  String? _respondingInvitationId;
  int _refreshGeneration = 0;
  Timer? _dateTimer;
  DateTime _renderedDate = _localCalendarDay(DateTime.now());

  static DateTime _localCalendarDay(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    _scheduleDateRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dateTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final today = _localCalendarDay(DateTime.now());
    if (today != _renderedDate) {
      setState(() => _renderedDate = today);
      _scheduleDateRefresh();
      refresh();
    }
  }

  void _scheduleDateRefresh() {
    _dateTimer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final remaining = midnight.difference(now);
    final delay =
        (remaining.isNegative ? Duration.zero : remaining) +
        const Duration(seconds: 1);
    _dateTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() => _renderedDate = _localCalendarDay(DateTime.now()));
      refresh();
      _scheduleDateRefresh();
    });
  }

  Future<void> refresh() async {
    final generation = ++_refreshGeneration;
    try {
      await ref.read(workoutRepositoryProvider).sync();
    } catch (_) {
      // Keep loading remote home data even when local sync fails.
    }
    if (!mounted || generation != _refreshGeneration) return;
    await Future.wait([
      _loadPendingSync(generation),
      _loadHomeSummary(generation),
      _loadProfile(generation),
    ]);
  }

  Future<void> _loadPendingSync(int generation) async {
    try {
      final pending = await ref.read(workoutRepositoryProvider).pending();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _pendingSyncCount = pending.length);
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _pendingSyncCount = 0);
    }
  }

  Future<void> _loadHomeSummary(int generation) async {
    try {
      final summary = await ref.read(progressRepositoryProvider).homeSummary();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _summary = summary;
        _summaryUnavailable = false;
        _bodyMap = summary.bodyMap;
        _bodyMapUnavailable = false;
        _streak = summary.consistency.currentStreakDays;
      });
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        try {
          final fallbackMap = await ref
              .read(progressRepositoryProvider)
              .currentWeekBodyMap();
          if (!mounted || generation != _refreshGeneration) return;
          setState(() {
            _summary = null;
            _summaryUnavailable = true;
            _bodyMap = fallbackMap;
            _bodyMapUnavailable = false;
            _streak = null;
          });
          return;
        } catch (_) {
          // Fall through to full unavailable state below.
        }
      }
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _summary = null;
        _summaryUnavailable = true;
        _bodyMap = null;
        _bodyMapUnavailable = true;
        _streak = null;
      });
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _summary = null;
        _summaryUnavailable = true;
        _bodyMap = null;
        _bodyMapUnavailable = true;
        _streak = null;
      });
    }
  }

  Future<void> _loadProfile(int generation) async {
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (!mounted || generation != _refreshGeneration) return;
      final savedSex = sexIdFromBackend(profile['sex'] as String?);
      final createdAtRaw = profile['createdAtUtc'] as String?;
      final parsedCreatedAt = createdAtRaw == null
          ? null
          : DateTime.tryParse(createdAtRaw);
      setState(() {
        _profileName = profile['displayName'] as String?;
        _profileHeightCm = profile['heightCm'] as num?;
        _profileWeightKg = profile['weightKg'] as num?;
        _accountCreatedAtUtc = parsedCreatedAt;
        if (savedSex.isNotEmpty) {
          _bodyGender = bodyGenderFromBackend(savedSex);
        }
      });
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _profileName = null;
        _profileHeightCm = null;
        _profileWeightKg = null;
        _accountCreatedAtUtc = null;
      });
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await ref.read(workoutRepositoryProvider).sync(manual: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not sync yet. Check your connection.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
        await refresh();
      }
    }
  }

  Future<void> _respondInvitation(String invitationId, String decision) async {
    if (_respondingInvitationId != null) return;
    setState(() => _respondingInvitationId = invitationId);
    try {
      await ref
          .read(progressRepositoryProvider)
          .respondToInvitation(invitationId, decision);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decision == 'accepted'
                  ? 'Joint workout invitation accepted.'
                  : 'Joint workout invitation declined.',
            ),
          ),
        );
      }
      await refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update invitation.')),
        );
      }
    } finally {
      if (mounted) setState(() => _respondingInvitationId = null);
    }
  }

  // Unused hero motivation copy kept commented out for now.
  // String get _motivation {
  //   final today = _summary?.todaySession;
  //   if (today != null && today.isScheduled) {
  //     return "Ready for today's planned workout?";
  //   }
  //   if (today != null && today.isCompleted) {
  //     return "Today's planned workout is complete. Great work.";
  //   }
  //   if (_bodyMap?.hasWorkoutHistory == false) {
  //     return 'Ready for your first workout? Your journey starts today.';
  //   }
  //   final weeklySets = _bodyMap?.groups.fold<int>(
  //     0,
  //     (n, item) => n + item.sets,
  //   );
  //   if (weeklySets != null && weeklySets > 0) {
  //     return '$weeklySets sets logged this week. Keep your momentum going.';
  //   }
  //   return 'Ready to move today? Your next session is yours to make.';
  // }

  void _startScheduled(HomeTodaySession session) {
    if (session.sessionId != null && session.exercises.isNotEmpty) {
      widget.onStartScheduled?.call(
        session.toTrainingProgram(),
        session.sessionId!,
      );
      return;
    }
    widget.onOpenWorkouts?.call();
  }

  void _startProgram(HomeTodaySession session) {
    if (session.exercises.isNotEmpty) {
      widget.onStartProgram?.call(session.toTrainingProgram());
      return;
    }
    widget.onOpenWorkouts?.call();
  }

  void _openMuscleMap() {
    final wasUnavailable = _bodyMapUnavailable || _summaryUnavailable;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (routeContext) => MuscleMapScreen(
              data: _bodyMap,
              unavailable: _bodyMapUnavailable,
              initialGender: _bodyGender,
              profileName: _profileName?.trim().isNotEmpty == true
                  ? _profileName!.trim()
                  : ref.read(authControllerProvider).displayName,
              heightCm: _profileHeightCm,
              weightKg: _profileWeightKg,
              onDataLoaded: (data) {
                if (!mounted) return;
                setState(() {
                  _bodyMap = data;
                  _bodyMapUnavailable = false;
                });
                if (_summaryUnavailable) refresh();
              },
              onBack: () => Navigator.of(routeContext).pop(),
            ),
          ),
        )
        .then((_) {
          if (mounted &&
              wasUnavailable &&
              (_bodyMap == null || _summary == null)) {
            refresh();
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(authControllerProvider.select((state) => state.uid), (
      previous,
      next,
    ) {
      if (previous == next) return;
      _refreshGeneration++;
      setState(() {
        _summary = null;
        _summaryUnavailable = false;
        _bodyMap = null;
        _bodyMapUnavailable = false;
        _bodyGender = BodyGender.male;
        _profileName = null;
        _profileHeightCm = null;
        _profileWeightKg = null;
        _accountCreatedAtUtc = null;
        _streak = null;
        _pendingSyncCount = 0;
      });
      if (next != null) refresh();
    });
    ref.listen<WorkoutSyncState>(workoutSyncStateProvider, (previous, next) {
      if (!mounted) return;
      if (previous != null && next.syncedRevision > previous.syncedRevision) {
        unawaited(refresh());
      } else if (previous?.pendingCount != next.pendingCount ||
          previous?.isSyncing != next.isSyncing) {
        setState(() {
          _pendingSyncCount = next.pendingCount;
          _syncing = next.isSyncing;
        });
      }
    });
    final auth = ref.watch(authControllerProvider);
    final name =
        (_profileName?.trim().isNotEmpty == true
                ? _profileName
                : auth.displayName)
            ?.trim();
    return Scaffold(
      body: HomeTab(
        imperial: ref.watch(useImperialUnitsProvider),
        key: ValueKey(auth.uid),
        onOpenMuscleMap: _openMuscleMap,
        displayName: name?.isNotEmpty == true ? name! : 'Athlete',
        // motivation: _motivation,
        bodyMap: _bodyMap,
        bodyMapUnavailable: _bodyMapUnavailable,
        bodyGender: _bodyGender,
        streak: _streak,
        summary: _summary,
        summaryUnavailable: _summaryUnavailable,
        accountCreatedAtUtc: _accountCreatedAtUtc,
        pendingSyncCount: _pendingSyncCount,
        syncing: _syncing,
        respondingInvitationId: _respondingInvitationId,
        onSyncNow: _syncNow,
        onRespondInvitation: _respondInvitation,
        onStartScheduled: _startScheduled,
        onStartProgram: _startProgram,
        onOpenWorkouts: widget.onOpenWorkouts,
        onOpenPlan: widget.onOpenPlan,
        onOpenProgress: widget.onOpenProgress,
      ),
    );
  }
}
