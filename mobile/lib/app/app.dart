import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync/workout_sync_service.dart';
import '../core/theme/gym_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/email_verification_screen.dart';
import '../features/auth/entry_screen.dart';
import '../features/onboarding/data/onboarding_options.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile/profile_repository.dart';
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
  String? _profileUid;
  Map<String, dynamic>? _loadedProfile;
  bool _loadingProfile = false;
  bool _requiresOnboarding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initialAuth = ref.read(authControllerProvider);
    if (initialAuth.status == AuthStatus.signedIn &&
        initialAuth.emailVerified) {
      Future.microtask(
        () => _loadAccountGate(
          initialAuth.uid ?? '',
          isNewAccount: initialAuth.isNewAccount,
        ),
      );
    }
  }

  Future<void> _loadAccountGate(
    String uid, {
    required bool isNewAccount,
  }) async {
    if (!mounted) return;
    setState(() {
      _profileUid = uid;
      _loadingProfile = true;
    });
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (!mounted) return;
      final currentAuth = ref.read(authControllerProvider);
      if (currentAuth.status != AuthStatus.signedIn ||
          (currentAuth.uid ?? '') != uid) {
        return;
      }
      final savedTheme = profile['themePreference'] as String?;
      final needsOnboarding =
          isNewAccount ||
          currentAuth.isNewAccount ||
          profile['onboardingCompleted'] == false;
      setState(() {
        _loadedProfile = profile;
        _requiresOnboarding = needsOnboarding;
        // Only apply server theme automatically for established accounts;
        // new/onboarding accounts keep the active app theme until the user chooses one.
        if (!needsOnboarding &&
            savedTheme != null &&
            savedTheme.trim().isNotEmpty) {
          _themeMode = themeModeFromBackend(savedTheme);
        }
        _loadingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      final currentAuth = ref.read(authControllerProvider);
      if (currentAuth.status != AuthStatus.signedIn ||
          (currentAuth.uid ?? '') != uid) {
        return;
      }
      setState(() {
        _loadedProfile = null;
        _requiresOnboarding = isNewAccount || currentAuth.isNewAccount;
        _loadingProfile = false;
      });
    }
  }

  String _fallbackDisplayName(AuthState authState) {
    final name = authState.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final email = authState.email?.trim() ?? '';
    if (email.contains('@')) {
      final prefix = email.split('@').first.trim();
      if (prefix.isNotEmpty) return prefix;
    }
    return 'Athlete';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final authState = ref.read(authControllerProvider);
      if (authState.status == AuthStatus.signedIn && authState.emailVerified) {
        unawaited(ref.read(workoutSyncServiceProvider).onAppResumed());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (next.status == AuthStatus.signedIn && next.emailVerified) {
        final nextUid = next.uid ?? '';
        if (_profileUid != nextUid) {
          _loadAccountGate(nextUid, isNewAccount: next.isNewAccount);
        }
      } else if (_profileUid != null ||
          _loadingProfile ||
          _requiresOnboarding ||
          _loadedProfile != null) {
        setState(() {
          _profileUid = null;
          _loadedProfile = null;
          _loadingProfile = false;
          _requiresOnboarding = false;
        });
      }
    });

    final authState = ref.watch(authControllerProvider);
    final status = authState.status;

    final Widget screen = switch (status) {
      AuthStatus.unknown => const StartupScreen(),
      AuthStatus.signedIn when !authState.emailVerified =>
        const EmailVerificationScreen(key: ValueKey('email-verification-flow')),
      AuthStatus.signedIn =>
        _loadingProfile || _profileUid != (authState.uid ?? '')
            ? const StartupScreen(key: ValueKey('onboarding-gate-loading'))
            : _requiresOnboarding
            ? OnboardingScreen(
                key: const ValueKey('onboarding-flow'),
                uid: authState.uid ?? '',
                initialProfile: _loadedProfile ?? const {},
                fallbackDisplayName: _fallbackDisplayName(authState),
                currentTheme: _themeMode,
                onThemePreview: (value) => setState(() => _themeMode = value),
                onComplete: (savedProfile) {
                  ref
                      .read(authControllerProvider.notifier)
                      .markOnboardingCompleted();
                  setState(() {
                    _loadedProfile = savedProfile;
                    _requiresOnboarding = false;
                    final savedTheme =
                        savedProfile['themePreference'] as String?;
                    if (savedTheme != null && savedTheme.trim().isNotEmpty) {
                      _themeMode = themeModeFromBackend(savedTheme);
                    }
                  });
                },
              )
            : AppShell(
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
