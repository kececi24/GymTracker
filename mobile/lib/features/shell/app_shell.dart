import 'package:flutter/material.dart';

import '../history/progress_screen.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';
import '../plan/plan_page.dart';
import '../workouts/training_programs.dart';
import '../workouts/workout_screen.dart';
import '../workouts/workouts_page.dart';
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
  final _profileKey = GlobalKey<ProfilePageState>();
  final _homeKey = GlobalKey<HomePageState>();
  final _planKey = GlobalKey<PlanPageState>();
  final _workoutKey = GlobalKey<WorkoutScreenState>();

  int _selectedIndex = 0;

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
      WorkoutsPage(workoutKey: _workoutKey, isActive: _selectedIndex == 2),
      PlanPage(
        key: _planKey,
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
      ProfilePage(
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
          if (index == 4) _profileKey.currentState?.refresh();
          if (index == 2) _workoutKey.currentState?.showPreferredLanding();
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}
