import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../dashboard/presentation/home_tab.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../history/progress_repository.dart';
import '../plan/plan_repository.dart';
import '../profile/profile_repository.dart';
import '../workouts/workout_repository.dart';

@visibleForTesting
int calculateWorkoutStreak(
  List<WorkoutHistory> history, {
  DateTime? now,
}) {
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
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => HomePageState();
}

class HomePageState extends ConsumerState<HomePage> {
  final Set<int> _completedLifts = {0, 1};
  BodyMapData? _bodyMap;
  bool _bodyMapUnavailable = false;
  String? _profileName;
  int? _streak;
  bool _todayHasSession = false;
  bool _todayCompletedSession = false;
  int _refreshGeneration = 0;
  Timer? _dateTimer;

  @override
  void initState() {
    super.initState();
    refresh();
    _scheduleDateRefresh();
  }

  @override
  void dispose() {
    _dateTimer?.cancel();
    super.dispose();
  }

  void _scheduleDateRefresh() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _dateTimer = Timer(midnight.difference(now) + const Duration(seconds: 1), () {
      if (!mounted) return;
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
      _loadBodyMap(generation),
      _loadProfile(generation),
      _loadProgress(generation),
      _loadTodayPlan(generation),
    ]);
  }

  Future<void> _loadBodyMap(int generation) async {
    try {
      final data = await ref.read(progressRepositoryProvider).currentWeekBodyMap();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _bodyMap = data;
        _bodyMapUnavailable = false;
      });
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _bodyMap = null;
        _bodyMapUnavailable = true;
      });
    }
  }

  Future<void> _loadProfile(int generation) async {
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _profileName = profile['displayName'] as String?);
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _profileName = null);
    }
  }

  Future<void> _loadProgress(int generation) async {
    try {
      final progress = await ref.read(progressRepositoryProvider).load();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _streak = calculateWorkoutStreak(progress.history));
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() => _streak = null);
    }
  }

  Future<void> _loadTodayPlan(int generation) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    try {
      final sessions = await ref.read(planRepositoryProvider).sessions(
        today.subtract(const Duration(days: 1)),
        today.add(const Duration(days: 2)),
      );
      if (!mounted || generation != _refreshGeneration) return;
      var hasUpcomingToday = false;
      var completedToday = false;
      for (final session in sessions) {
        if (session['cancelledAtUtc'] != null) continue;
        final start = DateTime.tryParse(session['localStart'] as String? ?? '');
        if (start == null ||
            start.year != today.year ||
            start.month != today.month ||
            start.day != today.day) {
          continue;
        }
        if (session['completedWorkoutId'] != null) {
          completedToday = true;
        } else {
          hasUpcomingToday = true;
        }
      }
      setState(() {
        _todayHasSession = hasUpcomingToday;
        _todayCompletedSession = completedToday;
      });
    } catch (_) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _todayHasSession = false;
        _todayCompletedSession = false;
      });
    }
  }

  String get _motivation {
    if (_todayHasSession) return "Ready for today's planned workout?";
    if (_todayCompletedSession) {
      return "Today's planned workout is complete. Great work.";
    }
    if (_bodyMap?.hasWorkoutHistory == false) {
      return 'Ready for your first workout? Your journey starts today.';
    }
    final weeklySets = _bodyMap?.groups.fold<int>(0, (n, item) => n + item.sets);
    if (weeklySets != null && weeklySets > 0) {
      return '$weeklySets sets logged this week. Keep your momentum going.';
    }
    return 'Ready to move today? Your next session is yours to make.';
  }

  void _toggleLift(int index) {
    setState(() {
      if (!_completedLifts.add(index)) _completedLifts.remove(index);
    });
  }

  void _openMuscleMap() {
    final wasUnavailable = _bodyMapUnavailable;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(
          builder: (routeContext) => MuscleMapScreen(
            data: _bodyMap,
            unavailable: _bodyMapUnavailable,
            onDataLoaded: (data) {
              if (!mounted) return;
              setState(() {
                _bodyMap = data;
                _bodyMapUnavailable = false;
              });
            },
            onBack: () => Navigator.of(routeContext).pop(),
          ),
        ))
        .then((_) {
          if (mounted && wasUnavailable && _bodyMap == null) refresh();
        });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      authControllerProvider.select((state) => state.uid),
      (previous, next) {
        if (previous == next) return;
        _refreshGeneration++;
        setState(() {
          _bodyMap = null;
          _bodyMapUnavailable = false;
          _profileName = null;
          _streak = null;
          _todayHasSession = false;
          _todayCompletedSession = false;
        });
        if (next != null) refresh();
      },
    );
    final authName = ref.watch(authControllerProvider).displayName;
    final name = (_profileName?.trim().isNotEmpty == true ? _profileName : authName)?.trim();
    return Scaffold(
      body: HomeTab(
        completedWorkoutIndexes: _completedLifts,
        onToggleWorkout: _toggleLift,
        onOpenMuscleMap: _openMuscleMap,
        displayName: name?.isNotEmpty == true ? name! : 'Athlete',
        motivation: _motivation,
        bodyMap: _bodyMap,
        bodyMapUnavailable: _bodyMapUnavailable,
        streak: _streak,
      ),
    );
  }
}
