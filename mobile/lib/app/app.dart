import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync/workout_sync_service.dart';
import '../core/theme/gym_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/entry_screen.dart';
import '../features/shell/app_shell.dart';
import 'startup_screen.dart';

class GymTrackerApp extends ConsumerStatefulWidget {
  const GymTrackerApp({super.key});

  @override
  ConsumerState<GymTrackerApp> createState() => _GymTrackerAppState();
}

class _GymTrackerAppState extends ConsumerState<GymTrackerApp>
    with WidgetsBindingObserver {
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(workoutSyncServiceProvider).onAppResumed());
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      authControllerProvider.select((state) => state.status),
    );

    final screen = switch (status) {
      AuthStatus.unknown => const StartupScreen(),
      AuthStatus.signedIn => AppShell(
        themeMode: _themeMode,
        onThemeChanged: (value) => setState(() => _themeMode = value),
      ),
      AuthStatus.signedOut || AuthStatus.authenticating => const AuthEntryFlow(
        key: ValueKey('auth-entry-flow'),
      ),
    };

    return MaterialApp(
      title: 'GymTracker',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: buildGymTheme(Brightness.light),
      darkTheme: buildGymTheme(Brightness.dark),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: screen,
      ),
    );
  }
}
