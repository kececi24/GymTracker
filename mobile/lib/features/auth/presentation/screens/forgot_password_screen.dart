import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import 'email_sent_screen.dart';
import '../controllers/password_reset_controller.dart';
import '../../auth_providers.dart';
import '../../../../shared/widgets/gym_form_field.dart';
import '../../../../shared/widgets/gym_primary_button.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../widgets/auth_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({this.initialEmail = '', super.key});

  final String initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEmail.trim();
    if (initial.isNotEmpty) {
      _emailController.text = initial;
    } else {
      final store = ref.read(passwordResetCooldownStoreProvider);
      _emailController.text = store.lastEmail ?? '';
      store.hydrate().then((_) {
        if (!mounted || _emailController.text.trim().isNotEmpty) {
          return;
        }
        final saved = store.lastEmail;
        if (saved != null && saved.isNotEmpty) {
          setState(() {
            _emailController.text = saved;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final ok = await ref
        .read(passwordResetControllerProvider(email).notifier)
        .send();
    if (!ok || !mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => EmailSentScreen(email: email)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final colorScheme = Theme.of(context).colorScheme;
    final email = _emailController.text.trim();
    final state = ref.watch(passwordResetControllerProvider(email));

    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return Scaffold(
      key: const ValueKey('forgot-password-screen'),
      backgroundColor: colors.background,
      body: GymHeroBackdrop.auth(
        scale: s,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 28 * s),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 48 * s),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.topLeft,
                              child: IconButton(
                                key: const ValueKey(
                                  'forgot-password-back-icon',
                                ),
                                onPressed: state.loading
                                    ? null
                                    : () => Navigator.of(context).maybePop(),
                                tooltip: 'Back',
                                style: IconButton.styleFrom(
                                  backgroundColor: colors.card,
                                  foregroundColor: colors.text,
                                  disabledForegroundColor: colors.muted,
                                  side: BorderSide(color: colors.hairline),
                                  minimumSize: Size.square(
                                    math.max(48.0, 48 * s),
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                                icon: Icon(Icons.chevron_left, size: 22 * s),
                              ),
                            ),
                            Container(
                              width: 82 * s,
                              height: 82 * s,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.accent.withValues(alpha: .12),
                                border: Border.all(
                                  color: colors.accent.withValues(alpha: .75),
                                  width: 2 * s,
                                ),
                              ),
                              child: Icon(
                                Icons.lock_reset_rounded,
                                color: colors.accent,
                                size: 38 * s,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 24 * s),
                        Text(
                          'Reset your password',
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
                          'Enter your account email and we will send you a link to choose a new password.',
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 14 * s,
                            height: 1.55,
                          ),
                        ),
                        SizedBox(height: 24 * s),
                        GymFormField(
                          fieldKey: const ValueKey('forgot-password-email'),
                          label: 'Email',
                          hint: 'you@example.com',
                          icon: Icons.mail_outline,
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          onChanged: (_) => setState(() {}),
                          onFieldSubmitted: (_) {
                            if (state.canSend) {
                              _sendResetEmail();
                            }
                          },
                          scale: s,
                        ),
                        if (state.errorMessage != null) ...[
                          SizedBox(height: 14 * s),
                          Container(
                            key: const ValueKey('forgot-password-error'),
                            padding: EdgeInsets.symmetric(
                              horizontal: 14 * s,
                              vertical: 12 * s,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.error.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(14 * s),
                              border: Border.all(
                                color: colorScheme.error.withValues(alpha: .35),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 18 * s,
                                  color: colorScheme.error,
                                ),
                                SizedBox(width: 8 * s),
                                Expanded(
                                  child: Text(
                                    state.errorMessage!,
                                    style: GymTypography.body(
                                      color: colorScheme.error,
                                      fontSize: 12.5 * s,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        SizedBox(height: 22 * s),
                        GymPrimaryButton(
                          buttonKey: const ValueKey('forgot-password-submit'),
                          label: state.cooldownSeconds > 0
                              ? formatCooldownLabel(state.cooldownSeconds)
                              : 'Send reset link',
                          isLoading: state.loading,
                          onPressed: state.canSend ? _sendResetEmail : null,
                          scale: s,
                        ),
                        SizedBox(height: 14 * s),
                        AuthFooterLink(
                          buttonKey: const ValueKey('forgot-password-back'),
                          prefix: 'Remembered it?',
                          action: 'Sign in',
                          onPressed: state.loading
                              ? null
                              : () => Navigator.of(context).maybePop(),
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
