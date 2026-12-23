import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../controllers/account_session_controller.dart';
import '../controllers/auth_controller.dart';
import '../../domain/auth_models.dart';
import '../../../../shared/widgets/gym_primary_button.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../widgets/auth_widgets.dart';

class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

enum _StatusTone { success, warning, error }

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  bool _checking = false;
  bool _resending = false;
  bool _signingOut = false;
  String? _statusMessage;
  _StatusTone _statusTone = _StatusTone.success;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_checkVerified(manual: false)),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkVerified(manual: false));
    }
  }

  Future<void> _checkVerified({required bool manual}) async {
    if (_checking || _signingOut || !mounted) {
      return;
    }

    if (manual) {
      setState(() {
        _checking = true;
        _statusMessage = null;
        _statusTone = _StatusTone.success;
      });
    } else {
      _checking = true;
    }

    try {
      final verified = await ref
          .read(authControllerProvider.notifier)
          .checkEmailVerified();
      if (!mounted) {
        return;
      }
      if (!verified && manual) {
        setState(() {
          _statusMessage = 'Your email is not verified yet. Open the link in your inbox and try again.';
          _statusTone = _StatusTone.warning;
        });
      }
    } on AuthFailure catch (error) {
      if (mounted && manual) {
        setState(() {
          _statusMessage = error.message;
          _statusTone = _StatusTone.error;
        });
      }
    } catch (_) {
      if (mounted && manual) {
        setState(() {
          _statusMessage = 'Could not check verification status. Try again.';
          _statusTone = _StatusTone.error;
        });
      }
    } finally {
      if (mounted) {
        if (manual) {
          setState(() => _checking = false);
        } else {
          _checking = false;
        }
      }
    }
  }

  Future<void> _resendEmail() async {
    if (_resending || _signingOut) {
      return;
    }
    setState(() {
      _resending = true;
      _statusMessage = null;
      _statusTone = _StatusTone.success;
    });

    try {
      await ref.read(authControllerProvider.notifier).resendEmailVerification();
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage =
            'Verification email sent. Check your inbox and spam folder.';
        _statusTone = _StatusTone.success;
      });
    } on AuthFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = error.message;
        _statusTone = _StatusTone.error;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Could not send verification email. Try again later.';
        _statusTone = _StatusTone.error;
      });
    } finally {
      if (mounted) {
        setState(() => _resending = false);
      }
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) {
      return;
    }
    setState(() {
      _signingOut = true;
      _statusMessage = null;
      _statusTone = _StatusTone.success;
    });
    final error = await ref
        .read(accountSessionControllerProvider.notifier)
        .signOut();
    if (mounted) {
      setState(() {
        _signingOut = false;
        _statusMessage = error;
        if (error != null) {
          _statusTone = _StatusTone.error;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final colorScheme = Theme.of(context).colorScheme;
    final authState = ref.watch(authControllerProvider);
    final email = authState.email?.trim() ?? 'your email address';

    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    final busy = _checking || _resending || _signingOut;

    return Scaffold(
      key: const ValueKey('email-verification-screen'),
      backgroundColor: colors.background,
      body: GymHeroBackdrop.auth(
        scale: s,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 28 * s),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 48 * s),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: AuthBrandMark(scale: s)),
                        SizedBox(height: 14 * s),
                        Text(
                          'EMAIL VERIFICATION',
                          textAlign: TextAlign.center,
                          style: GymTypography.display(
                            color: colors.accent,
                            fontSize: 13 * s,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.6 * s,
                          ),
                        ),
                        SizedBox(height: 22 * s),
                        Text(
                          'Verify your email',
                          textAlign: TextAlign.center,
                          style: GymTypography.display(
                            color: colors.text,
                            fontSize: 32 * s,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                            letterSpacing: -.6 * s,
                          ),
                        ),
                        SizedBox(height: 10 * s),
                        Text(
                          'We sent a verification link to $email. Open the link in your inbox, then return here — the app will detect your verified account automatically.',
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 14 * s,
                            height: 1.55,
                          ),
                        ),
                        if (_statusMessage != null) ...[
                          SizedBox(height: 18 * s),
                          Builder(
                            builder: (context) {
                              final toneColor = switch (_statusTone) {
                                _StatusTone.success => colors.green,
                                _StatusTone.warning => colors.amber,
                                _StatusTone.error => colorScheme.error,
                              };
                              final toneIcon = switch (_statusTone) {
                                _StatusTone.success =>
                                  Icons.mark_email_read_outlined,
                                _StatusTone.warning =>
                                  Icons.mark_email_unread_outlined,
                                _StatusTone.error => Icons.error_outline,
                              };
                              return Container(
                                key: const ValueKey('verify-status-message'),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14 * s,
                                  vertical: 12 * s,
                                ),
                                decoration: BoxDecoration(
                                  color: toneColor.withValues(alpha: .1),
                                  borderRadius: BorderRadius.circular(14 * s),
                                  border: Border.all(
                                    color: toneColor.withValues(alpha: .35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      toneIcon,
                                      size: 18 * s,
                                      color: toneColor,
                                    ),
                                    SizedBox(width: 8 * s),
                                    Expanded(
                                      child: Text(
                                        _statusMessage!,
                                        style: GymTypography.body(
                                          color:
                                              _statusTone == _StatusTone.error
                                              ? colorScheme.error
                                              : colors.text,
                                          fontSize: 12.5 * s,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                        SizedBox(height: 24 * s),
                        GymPrimaryButton(
                          buttonKey: const ValueKey('verify-check-button'),
                          label: "I've verified my email",
                          isLoading: _checking,
                          onPressed: busy
                              ? null
                              : () => _checkVerified(manual: true),
                          scale: s,
                        ),
                        SizedBox(height: 12 * s),
                        AuthSecondaryButton.email(
                          buttonKey: const ValueKey('verify-resend-button'),
                          label: _resending
                              ? 'Sending email…'
                              : 'Resend verification email',
                          onPressed: busy ? null : _resendEmail,
                          scale: s,
                        ),
                        SizedBox(height: 12 * s),
                        AuthFooterLink(
                          buttonKey: const ValueKey('verify-sign-out-button'),
                          prefix: 'Wrong email address?',
                          action: 'Sign out',
                          onPressed: _signingOut ? null : _signOut,
                          scale: s,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
