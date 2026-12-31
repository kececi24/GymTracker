import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/workout_sync_service.dart';
import '../../../shared/training/muscle_map_screen.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../plan/plan_providers.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/unit_preference.dart';
import '../../progress/data/progress_repository.dart';
import '../../progress/domain/home_summary_models.dart';
import '../../workouts/data/workout_repository.dart';
import '../../workouts/domain/training_programs.dart';
import 'home_controller.dart';
import 'home_tab.dart';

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

class HomePage extends ConsumerStatefulWidget {
  const HomePage({
    this.onStartScheduled,
    this.onStartProgram,
    this.onOpenWorkouts,
    this.onOpenPlan,
    this.onOpenCoach,
    this.onOpenProgress,
    this.now = DateTime.now,
    super.key,
  });

  final void Function(TrainingProgram program, String sessionId)?
  onStartScheduled;
  final ValueChanged<TrainingProgram>? onStartProgram;
  final VoidCallback? onOpenWorkouts;
  final VoidCallback? onOpenPlan;
  final VoidCallback? onOpenCoach;
  final VoidCallback? onOpenProgress;
  final DateTime Function() now;

  @override
  ConsumerState<HomePage> createState() => HomePageState();
}

class HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  late final HomeController _controller;
  Timer? _dateTimer;
  late DateTime _renderedDate;

  static DateTime _localCalendarDay(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  void initState() {
    super.initState();
    _renderedDate = _localCalendarDay(widget.now());
    _controller = HomeController(
      ref.read(progressRepositoryProvider),
      ref.read(profileRepositoryProvider),
      ref.read(workoutRepositoryProvider),
    )..addListener(_onHomeChanged);
    ref.listenManual(
      authControllerProvider.select((state) => state.uid),
      (_, uid) => _controller.setAccount(uid),
      fireImmediately: true,
    );
    ref.listenManual<WorkoutSyncState>(
      workoutSyncStateProvider,
      _controller.updateSyncState,
      fireImmediately: true,
    );
    WidgetsBinding.instance.addObserver(this);
    _scheduleDateRefresh();
  }

  void _onHomeChanged() => setState(() {});

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dateTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _refreshIfDateChanged()) {
      _scheduleDateRefresh();
    }
  }

  bool _refreshIfDateChanged() {
    final today = _localCalendarDay(widget.now());
    if (today == _renderedDate) return false;
    setState(() => _renderedDate = today);
    unawaited(refresh());
    return true;
  }

  void _scheduleDateRefresh() {
    _dateTimer?.cancel();
    final now = widget.now().toLocal();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _dateTimer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      () {
        _refreshIfDateChanged();
        _scheduleDateRefresh();
      },
    );
  }

  Future<void> refresh() => _controller.refresh();

  void _syncNow() {
    unawaited(
      _controller.syncNow(
        onResult: (result) {
          if (result == HomeActionResult.failed) {
            _showMessage('Could not sync yet. Check your connection.');
          }
        },
      ),
    );
  }

  void _respondInvitation(String invitationId, String decision) {
    unawaited(
      _controller.respondToInvitation(
        invitationId,
        decision,
        onResult: (result) {
          if (mounted &&
              result != HomeActionResult.failed &&
              decision == 'accepted') {
            unawaited(ref.read(acceptedInvitationRemindersProvider)());
          }
          final message = switch ((result, decision)) {
            (HomeActionResult.failed, _) => 'Could not update invitation.',
            (_, 'accepted') => 'Joint workout invitation accepted.',
            _ => 'Joint workout invitation declined.',
          };
          _showMessage(message);
        },
      ),
    );
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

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

  Future<void> _openMuscleMap() async {
    final account = _controller.accountGeneration;
    final bodyMap = _controller.bodyMap;
    final bodyMapUnavailable = _controller.bodyMapUnavailable;
    final wasUnavailable = bodyMapUnavailable || _controller.summaryUnavailable;
    final gender = _controller.bodyGender;
    final height = _controller.profileHeightCm;
    final weight = _controller.profileWeightKg;
    final auth = ref.read(authControllerProvider);
    final profileName = _controller.profileName?.trim();

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => MuscleMapScreen(
          data: bodyMap,
          unavailable: bodyMapUnavailable,
          initialGender: gender,
          profileName: profileName?.isNotEmpty == true
              ? profileName
              : auth.displayName,
          heightCm: height,
          weightKg: weight,
          loadBodyMap: () => _controller.loadBodyMap(account),
          onDataLoaded: (data) => _controller.applyBodyMap(account, data),
          onBack: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
    if (mounted) {
      _controller.refreshAfterMap(account, wasUnavailable: wasUnavailable);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final profileName = _controller.profileName?.trim();
    final name = profileName?.isNotEmpty == true
        ? profileName
        : auth.displayName?.trim();
    final summary = _controller.summary;
    return Scaffold(
      body: HomeTab(
        imperial: ref.watch(useImperialUnitsProvider),
        key: ValueKey(auth.uid),
        now: widget.now(),
        onOpenMuscleMap: _openMuscleMap,
        displayName: name?.isNotEmpty == true ? name! : 'Athlete',
        bodyMap: _controller.bodyMap,
        bodyMapUnavailable: _controller.bodyMapUnavailable,
        bodyGender: _controller.bodyGender,
        streak: summary?.consistency.currentStreakDays,
        summary: summary,
        summaryUnavailable: _controller.summaryUnavailable,
        accountCreatedAtUtc: _controller.accountCreatedAtUtc,
        pendingSyncCount: _controller.pendingSyncCount,
        syncing: _controller.syncing,
        respondingInvitationId: _controller.respondingInvitationId,
        onSyncNow: _syncNow,
        onRespondInvitation: _respondInvitation,
        onStartScheduled: _startScheduled,
        onStartProgram: _startProgram,
        onOpenWorkouts: widget.onOpenWorkouts,
        onOpenPlan: widget.onOpenPlan,
        ownerUid: auth.uid ?? '',
        onOpenCoach: widget.onOpenCoach,
        onOpenProgress: widget.onOpenProgress,
      ),
    );
  }
}
