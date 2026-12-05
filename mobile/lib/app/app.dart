import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/auth_screen.dart';
import '../features/dashboard/presentation/home_tab.dart';
import '../features/shell/app_shell.dart';
import '../core/theme/gym_theme.dart';
import 'startup_screen.dart';

class GymTrackerApp extends ConsumerStatefulWidget {
  const GymTrackerApp({this.homeAnatomyBuilder, super.key});

  final AnatomyBuilder? homeAnatomyBuilder;

  @override
  ConsumerState<GymTrackerApp> createState() => _GymTrackerAppState();
}

class _GymTrackerAppState extends ConsumerState<GymTrackerApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      authControllerProvider.select((state) => state.status),
    );

    final screen = switch (status) {
      AuthStatus.unknown => const StartupScreen(),
      AuthStatus.signedIn => AppShell(
        homeAnatomyBuilder: widget.homeAnatomyBuilder,
        themeMode: _themeMode,
        onThemeChanged: (value) => setState(() => _themeMode = value),
      ),
      AuthStatus.signedOut || AuthStatus.authenticating => const AuthScreen(),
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
