import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../coach/presentation/screens/coach_hub_screen.dart';
import '../home/presentation/home_page.dart';
import '../plan/presentation/screens/plan_page.dart';
import '../profile/presentation/screens/friends_screen.dart';
import '../profile/presentation/screens/profile_screen.dart';
import '../progress/presentation/progress_screen.dart';
import '../workouts/domain/training_programs.dart';
import '../workouts/presentation/screens/workout_screen.dart';
import '../workouts/presentation/workouts_page.dart';
import '../../shared/widgets/gymvia/tactile_pressable.dart';
import 'dashboard_bottom_navigation.dart';
import 'gymvia_shell_header.dart';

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

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  static const int _homeIndex = 0;
  static const int _progressIndex = 1;
  static const int _workoutIndex = 2;
  static const int _planIndex = 3;
  static const int _coachIndex = 4;
  static const int _friendsIndex = 5;
  static const int _profileIndex = 6;

  final _progressKey = GlobalKey<ProgressScreenState>();
  final _profileKey = GlobalKey<ProfileScreenState>();
  final _homeKey = GlobalKey<HomePageState>();
  final _planKey = GlobalKey<PlanPageState>();
  final _workoutKey = GlobalKey<WorkoutScreenState>();

  late final AnimationController _tabTransition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1.0,
  );
  late final Animation<double> _tabCurve = CurvedAnimation(
    parent: _tabTransition,
    curve: kGymViaEaseOut,
  );

  int _selectedIndex = _homeIndex;
  bool _progressShowsTransformation = false;

  @override
  void dispose() {
    _tabTransition.dispose();
    super.dispose();
  }

  void _setSelectedIndex(int index) {
    final changed = index != _selectedIndex;
    setState(() => _selectedIndex = index);
    if (!changed) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _tabTransition.value = 1.0;
    } else {
      _tabTransition.forward(from: 0.0);
    }
  }

  Future<void> _waitForNextFrame() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  Future<void> _createProgramFromPlan(DateTime selectedDate) async {
    _setSelectedIndex(_workoutIndex);
    await _waitForNextFrame();
    if (!mounted) return;
    final workoutState = _workoutKey.currentState;
    if (workoutState == null) return;
    final created = await workoutState.openCreateProgramEditor();
    if (!created || !mounted) return;
    _setSelectedIndex(_planIndex);
    await _waitForNextFrame();
    if (!mounted) return;
    await _planKey.currentState?.openScheduleAfterProgramCreated(selectedDate);
  }

  void _selectIndex(int index) {
    if (index == _homeIndex) _homeKey.currentState?.refresh();
    if (index == _planIndex) _planKey.currentState?.refresh();
    if (index == _progressIndex) {
      _progressKey.currentState?.closeDetail();
      _progressKey.currentState?.refresh();
    }
    if (index == _profileIndex) _profileKey.currentState?.refresh();
    if (index == _workoutIndex) _workoutKey.currentState?.showHub();
    _setSelectedIndex(index);
  }

  String _headerTitleFor(int index) => switch (index) {
    _homeIndex => 'GymVia',
    _progressIndex =>
      _progressShowsTransformation ? 'Transformation' : 'Progress',
    _workoutIndex => 'Train',
    _planIndex => 'My Plan',
    _coachIndex => 'AI Coach',
    _friendsIndex => 'Friends',
    _profileIndex => 'Profile',
    _ => 'GymVia',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final pages = [
      // 0: Home
      HomePage(
        key: _homeKey,
        onStartScheduled: (TrainingProgram program, String sessionId) {
          _setSelectedIndex(_workoutIndex);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadScheduledProgram(
              program,
              sessionId,
            ),
          );
        },
        onStartProgram: (TrainingProgram program) {
          _setSelectedIndex(_workoutIndex);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadProgram(program),
          );
        },
        onOpenWorkouts: () {
          _workoutKey.currentState?.showPreferredLanding();
          _setSelectedIndex(_workoutIndex);
        },
        onOpenCoach: () => _setSelectedIndex(_coachIndex),
        onOpenPlan: () {
          _planKey.currentState?.refresh();
          _setSelectedIndex(_planIndex);
        },
        onOpenProgress: () {
          _progressKey.currentState?.closeDetail();
          _progressKey.currentState?.refresh();
          _setSelectedIndex(_progressIndex);
        },
      ),
      // 1: Progress
      ProgressScreen(
        key: _progressKey,
        onTransformationModeChanged: (isTransform) {
          if (_progressShowsTransformation != isTransform) {
            setState(() => _progressShowsTransformation = isTransform);
          }
        },
        onOpenWorkouts: () {
          _workoutKey.currentState?.showPreferredLanding();
          _setSelectedIndex(_workoutIndex);
        },
      ),
      // 2: Train (Workouts)
      WorkoutsPage(
        workoutKey: _workoutKey,
        isActive: _selectedIndex == _workoutIndex,
        accountDisplayName: () => _profileKey.currentState?.accountDisplayName,
      ),
      // 3: Plan
      PlanPage(
        key: _planKey,
        onCreateProgram: _createProgramFromPlan,
        onStart: (TrainingProgram program, String sessionId) {
          _setSelectedIndex(_workoutIndex);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _workoutKey.currentState?.loadScheduledProgram(
              program,
              sessionId,
            ),
          );
        },
      ),
      // 4: AI Coach (mounted lazily once opened so background tabs stay light)
      if (_selectedIndex == _coachIndex)
        CoachHubScreen(
          showBackButton: false,
          onStartSuggestedWorkout: (program) {
            _setSelectedIndex(_workoutIndex);
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _workoutKey.currentState?.loadProgram(program),
            );
          },
          readCatalogue: () async =>
              await _workoutKey.currentState?.coachCatalogue() ?? const [],
          // The editor is a Navigator route just like the chat. Keep Coach
          // selected underneath it so Back returns to the originating tab.
          onReviewProgram: (proposal) =>
              _workoutKey.currentState?.reviewCoachProgram(proposal),
          onProgramSaved: () {
            _workoutKey.currentState?.refreshFromCoach(reloadLibrary: true);
            _planKey.currentState?.refresh();
          },
          onWorkoutSaved: () {
            _workoutKey.currentState?.refreshFromCoach();
            _progressKey.currentState?.refresh();
            _homeKey.currentState?.refresh();
          },
          onCustomExerciseCreated: (exercise) {
            _workoutKey.currentState?.addCustomExercise(exercise);
          },
        )
      else
        const SizedBox.shrink(),
      // 5: Friends (reached via top header action; return to Home via dock/brand)
      if (_selectedIndex == _friendsIndex)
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
      // 6: Profile (reached via top header action; retains _profileKey)
      ProfileScreen(
        key: _profileKey,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
      ),
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      key: const ValueKey('app-shell'),
      backgroundColor: colors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Ambient live theme-synced radial glow auras (`app_shell.rml`)
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: -48,
                  right: -72,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: kGymViaEaseOut,
                    width: 310,
                    height: 310,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.accent.withValues(alpha: isDark ? 0.14 : 0.20),
                          colors.accent.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.72],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -64,
                  left: -76,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: kGymViaEaseOut,
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.accentBright.withValues(
                            alpha: isDark ? 0.10 : 0.18,
                          ),
                          colors.accentBright.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.72],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              GymViaShellHeader(
                title: _headerTitleFor(_selectedIndex),
                isFriendsSelected: _selectedIndex == _friendsIndex,
                isProfileSelected: _selectedIndex == _profileIndex,
                onTapHome: () => _selectIndex(_homeIndex),
                onTapFriends: () => _selectIndex(_friendsIndex),
                onTapProfile: () => _selectIndex(_profileIndex),
              ),
              Expanded(
                child: ClipRect(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (var index = 0; index < pages.length; index++)
                          Offstage(
                            offstage: index != _selectedIndex,
                            child: TickerMode(
                              enabled: index == _selectedIndex,
                              child: AnimatedBuilder(
                                animation: index == _selectedIndex
                                    ? _tabCurve
                                    : kAlwaysCompleteAnimation,
                                child: pages[index],
                                builder: (context, child) {
                                  final t = index == _selectedIndex
                                      ? _tabCurve.value
                                      : 1.0;
                                  final dy = (1.0 - t) * 28.0;
                                  final opacity = (0.15 + 0.85 * t).clamp(
                                    0.0,
                                    1.0,
                                  );
                                  return Transform.translate(
                                    offset: Offset(0, dy),
                                    child: Opacity(
                                      opacity: opacity,
                                      child: child,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: DashboardBottomNavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectIndex,
      ),
    );
  }
}
