import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../dashboard/presentation/home_tab.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../history/progress_repository.dart';
import '../plan/plan_repository.dart';
import '../profile/profile_repository.dart';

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

  void refresh() {
    _loadBodyMap();
    _loadProfile();
    _loadProgress();
    _loadTodayPlan();
  }

  Future<void> _loadBodyMap() async {
    try {
      final data = await ref.read(progressRepositoryProvider).currentWeekBodyMap();
      if (!mounted) return;
      setState(() {
        _bodyMap = data;
        _bodyMapUnavailable = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _bodyMap = null;
          _bodyMapUnavailable = true;
        });
      }
    }
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (mounted) {
        setState(() => _profileName = profile['displayName'] as String?);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _profileName = null);
      }
    }
  }

  Future<void> _loadProgress() async {
    try {
      final progress = await ref.read(progressRepositoryProvider).load();
      if (mounted) {
        setState(() => _streak = _currentStreak(progress.history));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _streak = null);
      }
    }
  }

  Future<void> _loadTodayPlan() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    try {
      final sessions = await ref.read(planRepositoryProvider).sessions(
        today.subtract(const Duration(days: 1)),
        today.add(const Duration(days: 2)),
      );
      if (!mounted) return;
      setState(() => _todayHasSession = sessions.any((session) {
        if (session['cancelledAtUtc'] != null) return false;
        final start = DateTime.tryParse(session['localStart'] as String? ?? '');
        return start != null &&
            start.year == today.year &&
            start.month == today.month &&
            start.day == today.day;
      }));
    } catch (_) {
      if (mounted) {
        setState(() => _todayHasSession = false);
      }
    }
  }

  int _currentStreak(List<WorkoutHistory> history) {
    final days = {
      for (final workout in history)
        DateTime(
          workout.performedAtUtc.toLocal().year,
          workout.performedAtUtc.toLocal().month,
          workout.performedAtUtc.toLocal().day,
        ),
    };
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  String get _motivation {
    if (_todayHasSession) return "Ready for today's planned workout?";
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
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (routeContext) => MuscleMapScreen(
        data: _bodyMap,
        onBack: () => Navigator.of(routeContext).pop(),
        statusMessage: _bodyMapUnavailable ? 'Muscle map unavailable. Try again from Home.' : null,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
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
