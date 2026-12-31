import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../controllers/password_reset_controller.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';
import '../widgets/auth_widgets.dart';

class EmailSentScreen extends ConsumerWidget {
  const EmailSentScreen({required this.email, super.key});

  final String email;

  String get _maskedEmail {
    final parts = email.split('@');
    if (parts.length != 2 || parts[0].isEmpty) {
      return email;
    }
    final visible = parts[0][0];
    final stars = '*' * (parts[0].length - 1).clamp(1, 5);
    return '$visible$stars@${parts[1]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.gym;
    final colorScheme = Theme.of(context).colorScheme;
    final state = ref.watch(passwordResetControllerProvider(email));
    final notifier = ref.read(passwordResetControllerProvider(email).notifier);

    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return Scaffold(
      key: const ValueKey('email-sent-screen'),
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
                        Center(
                          child: Container(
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
                              Icons.mark_email_read_rounded,
                              color: colors.accent,
                              size: 38 * s,
                            ),
                          ),
                        ),
                        SizedBox(height: 24 * s),
                        Text(
                          'Check your email',
                          textAlign: TextAlign.center,
                          style: GymTypography.display(
                            color: colors.text,
                            fontSize: 32 * s,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                            letterSpacing: -.6 * s,
                          ),
                        ),
                        SizedBox(height: 12 * s),
                        Text(
                          'We sent a reset link if an account exists for',
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 14 * s,
                            height: 1.5,
                          ),
                        ),
                        SizedBox(height: 6 * s),
                        Text(
                          _maskedEmail,
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.text,
                            fontSize: 15 * s,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: 8 * s),
                        Text(
                          'Open the link to set a new password.',
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: colors.muted,
                            fontSize: 14 * s,
                            height: 1.5,
                          ),
                        ),
                        SizedBox(height: 20 * s),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16 * s,
                            vertical: 14 * s,
                          ),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(14 * s),
                            border: Border.all(color: colors.hairline),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.mark_email_unread_outlined,
                                color: colors.accent,
                                size: 20 * s,
                              ),
                              SizedBox(width: 10 * s),
                              Expanded(
                                child: Text(
                                  "Didn't see it? Check your spam or junk folder.",
                                  style: GymTypography.body(
                                    color: colors.muted,
                                    fontSize: 12.5 * s,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (state.errorMessage != null) ...[
                          SizedBox(height: 14 * s),
                          Container(
                            key: const ValueKey('email-sent-error'),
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
                        SizedBox(height: 22 * s),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: state.resentSuccess
                              ? Padding(
                                  key: const ValueKey('email-sent-resent'),
                                  padding: EdgeInsets.only(bottom: 14 * s),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        color: colors.green,
                                        size: 18 * s,
                                      ),
                                      SizedBox(width: 6 * s),
                                      Flexible(
                                        child: Text(
                                          'Reset link sent again',
                                          textAlign: TextAlign.center,
                                          style: GymTypography.body(
                                            color: colors.green,
                                            fontSize: 13 * s,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey('email-sent-idle'),
                                ),
                        ),
                        AuthSecondaryButton.email(
                          buttonKey: const ValueKey('email-sent-resend'),
                          label: state.loading
                              ? 'Sending email…'
                              : state.canSend
                              ? 'Resend email'
                              : formatCooldownLabel(state.cooldownSeconds),
                          onPressed: state.canSend
                              ? () => notifier.send(showResentSuccess: true)
                              : null,
                          scale: s,
                        ),
                        SizedBox(height: 14 * s),
                        AuthFooterLink(
                          buttonKey: const ValueKey('email-sent-back'),
                          prefix: 'Done here?',
                          action: 'Back to sign in',
                          onPressed: () => Navigator.of(context).maybePop(),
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
