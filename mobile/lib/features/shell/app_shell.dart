import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/presentation/controllers/auth_controller.dart';
import '../profile/presentation/screens/friends_screen.dart';

import '../progress/presentation/progress_screen.dart';
import '../home/presentation/home_page.dart';
import '../profile/presentation/screens/profile_screen.dart';
import '../plan/presentation/screens/plan_page.dart';
import '../workouts/domain/training_programs.dart';
import '../workouts/presentation/screens/workout_screen.dart';
import '../workouts/presentation/workouts_page.dart';
import 'dashboard_bottom_navigation.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    required this.themeMode,
    required this.onThemeChanged,
    super.key,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _progressKey = GlobalKey<ProgressScreenState>();
  final _profileKey = GlobalKey<ProfileScreenState>();
  final _homeKey = GlobalKey<HomePageState>();
  final _planKey = GlobalKey<PlanPageState>();
  final _workoutKey = GlobalKey<WorkoutScreenState>();

  int _selectedIndex = 0;

  Future<void> _waitForNextFrame() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  Future<void> _createProgramFromPlan(DateTime selectedDate) async {
    setState(() => _selectedIndex = 2);
    await _waitForNextFrame();
    if (!mounted) return;
    final workoutState = _workoutKey.currentState;
    if (workoutState == null) return;
    final created = await workoutState.openCreateProgramEditor();
    if (!created || !mounted) return;
    setState(() => _selectedIndex = 3);
    await _waitForNextFrame();
    if (!mounted) return;
    await _planKey.currentState?.openScheduleAfterProgramCreated(selectedDate);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        key: _homeKey,
        onStartScheduled: (TrainingProgram program, String sessionId) {
          setState(() => _selectedIndex = 2);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadScheduledProgram(
              program,
              sessionId,
            ),
          );
        },
        onStartProgram: (TrainingProgram program) {
          setState(() => _selectedIndex = 2);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadProgram(program),
          );
        },
        onOpenWorkouts: () {
          _workoutKey.currentState?.showPreferredLanding();
          setState(() => _selectedIndex = 2);
        },
        onOpenPlan: () {
          _planKey.currentState?.refresh();
          setState(() => _selectedIndex = 3);
        },
        onOpenProgress: () {
          _progressKey.currentState?.closeDetail();
          _progressKey.currentState?.refresh();
          setState(() => _selectedIndex = 1);
        },
      ),
      ProgressScreen(
        key: _progressKey,
        onOpenWorkouts: () {
          _workoutKey.currentState?.showPreferredLanding();
          setState(() => _selectedIndex = 2);
        },
      ),
      WorkoutsPage(
        workoutKey: _workoutKey,
        isActive: _selectedIndex == 2,
        accountDisplayName: () => _profileKey.currentState?.accountDisplayName,
      ),
      PlanPage(
        key: _planKey,
        onCreateProgram: _createProgramFromPlan,
        onStart: (TrainingProgram program, String sessionId) {
          setState(() => _selectedIndex = 2);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadScheduledProgram(
              program,
              sessionId,
            ),
          );
        },
      ),
      if (_selectedIndex == 4)
        Consumer(
          builder: (context, ref, _) {
            final uid = ref.watch(
              authControllerProvider.select((state) => state.uid),
            );
            return uid == null
                ? const Center(child: Text('Sign in to view friends.'))
                : FriendsScreen(key: ValueKey(uid), friendCode: uid);
          },
        )
      else
        const SizedBox.shrink(),
      ProfileScreen(
        key: _profileKey,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
      ),
    ];
    return Scaffold(
      key: const ValueKey('app-shell'),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: DashboardBottomNavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == 0) _homeKey.currentState?.refresh();
          if (index == 3) _planKey.currentState?.refresh();
          if (index == 1) {
            _progressKey.currentState?.closeDetail();
            _progressKey.currentState?.refresh();
          }
          if (index == 5) _profileKey.currentState?.refresh();
          if (index == 2) _workoutKey.currentState?.showHub();
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}
