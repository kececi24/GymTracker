import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/sync/workout_sync_service.dart';
import '../core/theme/gym_palette_provider.dart';
import '../core/theme/gym_theme.dart';
import '../core/theme/gym_typography.dart';
import '../core/time/device_timezone.dart';
import '../features/auth/domain/account_deletion_receipt.dart';
import '../features/auth/presentation/controllers/account_session_controller.dart';
import '../features/auth/presentation/controllers/auth_controller.dart';
import '../features/auth/presentation/screens/email_verification_screen.dart';
import '../features/auth/presentation/screens/entry_screen.dart';
import '../shared/widgets/gym_primary_button.dart';
import '../features/onboarding/data/onboarding_options.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile/data/goals_preferences_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/presentation/unit_preference.dart';
import '../features/progress/presentation/exercise_record_selection.dart';
import '../features/shell/app_shell.dart';
import '../shared/rive/gymvia_rive_loader.dart';
import 'startup_screen.dart';

class GymTrackerApp extends ConsumerStatefulWidget {
  const GymTrackerApp({super.key});

  @override
  ConsumerState<GymTrackerApp> createState() => _GymTrackerAppState();
}

class _GymTrackerAppState extends ConsumerState<GymTrackerApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  ThemeMode _themeMode = ThemeMode.dark;
  String? _profileUid;
  Map<String, dynamic>? _loadedProfile;
  bool _loadingProfile = false;
  bool _requiresOnboarding = false;
  bool _showingAccountDeletedDialog = false;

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
    ref.read(unitPreferenceProvider.notifier).resetToLocale();
    ref.read(exerciseRecordSelectionsProvider.notifier).reset();
    unawaited(
      ref.read(exerciseRecordSelectionsProvider.notifier).loadForAccount(uid),
    );
    setState(() {
      _profileUid = uid;
      _loadingProfile = true;
    });
    try {
      final profile = await ref.read(profileRepositoryProvider).load();
      if (!_isSignedInAs(uid)) return;
      await ref
          .read(unitPreferenceProvider.notifier)
          .rememberAccountPreference(
            uid,
            profile[measurementUnitPreferenceKey],
          );
      if (!_isSignedInAs(uid)) return;
      final timezone = await _syncDeviceTimezone(
        uid,
        profile['displayTimezone'] as String?,
      );
      if (!_isSignedInAs(uid)) return;
      final currentAuth = ref.read(authControllerProvider);
      final savedTheme = profile['themePreference'] as String?;
      final needsOnboarding =
          isNewAccount ||
          currentAuth.isNewAccount ||
          profile['onboardingCompleted'] == false;
      setState(() {
        _loadedProfile = timezone == null
            ? profile
            : {...profile, 'displayTimezone': timezone};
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
      if (!_isSignedInAs(uid)) return;
      final cachedUnit = await ref
          .read(unitPreferenceProvider.notifier)
          .readCachedAccountPreference(uid);
      if (!_isSignedInAs(uid)) return;
      ref
          .read(unitPreferenceProvider.notifier)
          .applySavedPreference(cachedUnit);
      final currentAuth = ref.read(authControllerProvider);
      setState(() {
        _loadedProfile = null;
        _requiresOnboarding = isNewAccount || currentAuth.isNewAccount;
        _loadingProfile = false;
      });
    }
  }

  bool _isSignedInAs(String uid) {
    if (!mounted) return false;
    final auth = ref.read(authControllerProvider);
    return auth.status == AuthStatus.signedIn &&
        auth.emailVerified &&
        (auth.uid ?? '') == uid;
  }

  Future<String?> _syncDeviceTimezone(String uid, String? savedTimezone) async {
    try {
      final timezone = await ref.read(deviceTimezoneReaderProvider)();
      if (timezone == null ||
          timezone == savedTimezone ||
          !_isSignedInAs(uid)) {
        return null;
      }
      final preferences = await ref
          .read(goalsPreferencesRepositoryProvider)
          .updatePreferences({'displayTimezone': timezone});
      return preferences.displayTimezone;
    } catch (_) {
      // Keep the saved zone if the device lookup or preference update fails.
      return null;
    }
  }

  Future<void> _refreshDeviceTimezone(String uid) async {
    final profile = _loadedProfile;
    if (_loadingProfile || _profileUid != uid || profile == null) return;
    final timezone = await _syncDeviceTimezone(
      uid,
      profile['displayTimezone'] as String?,
    );
    if (timezone != null && _isSignedInAs(uid)) {
      _loadedProfile = {...?_loadedProfile, 'displayTimezone': timezone};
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
        if (!_requiresOnboarding) {
          unawaited(_refreshDeviceTimezone(authState.uid ?? ''));
        }
      }
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    ref.invalidate(useImperialUnitsProvider);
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
        ref.read(unitPreferenceProvider.notifier).resetToLocale();
        ref.read(exerciseRecordSelectionsProvider.notifier).reset();
        setState(() {
          _profileUid = null;
          _loadedProfile = null;
          _loadingProfile = false;
          _requiresOnboarding = false;
        });
      }
    });
    ref.listen<AccountDeletionReceipt?>(accountSessionControllerProvider, (
      previous,
      next,
    ) {
      if (next != null && !_showingAccountDeletedDialog) {
        _showingAccountDeletedDialog = true;
        setState(() => _themeMode = ThemeMode.dark);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showAccountDeletedDialog();
        });
      }
    });

    final authState = ref.watch(authControllerProvider);
    final palette = ref.watch(gymPaletteProvider);
    // Warm up the shared Rive animation bundle once during startup.
    ref.watch(gymViaRiveBundleProvider);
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
                onSkip: () => setState(() => _requiresOnboarding = false),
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
                  unawaited(_refreshDeviceTimezone(authState.uid ?? ''));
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
      navigatorKey: _navigatorKey,
      title: 'GymVia',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: buildGymTheme(Brightness.light, palette: palette),
      darkTheme: buildGymTheme(Brightness.dark, palette: palette),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: screen,
      ),
    );
  }

  Future<void> _showAccountDeletedDialog() async {
    final navContext = _navigatorKey.currentContext;
    if (navContext == null) {
      _showingAccountDeletedDialog = false;
      return;
    }
    await showDialog<void>(
      context: navContext,
      barrierDismissible: true,
      builder: (ctx) {
        final colors = ctx.gym;
        return Dialog(
          key: const ValueKey('account-deleted-dialog'),
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.hairline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: colors.green.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.green.withValues(alpha: .28),
                        ),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: colors.green,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'ACCOUNT DELETED',
                        style: GymTypography.display(
                          fontSize: 16,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Your account and personal workout data have been permanently deleted.',
                  style: GymTypography.body(
                    fontSize: 13,
                    color: colors.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                GymPrimaryButton(
                  buttonKey: const ValueKey('account-deleted-done'),
                  label: 'DONE',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
    _showingAccountDeletedDialog = false;
    if (mounted) {
      ref.read(accountSessionControllerProvider.notifier).acknowledgeDeletion();
    }
  }
}
