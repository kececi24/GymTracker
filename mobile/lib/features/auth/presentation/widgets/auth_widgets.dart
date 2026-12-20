import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

/// Circular biceps brand emblem matching the reference `AuthBrandMark`.
class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({
    this.logoAsset = 'assets/images/biceps_logo.webp',
    this.scale = 1.0,
    super.key,
  });

  final String logoAsset;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      width: 86 * scale,
      height: 86 * scale,
      padding: EdgeInsets.all(10 * scale),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.accent.withValues(alpha: .08),
        border: Border.all(
          color: colors.accent.withValues(alpha: .75),
          width: 2 * scale,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: .2),
            blurRadius: 26 * scale,
            offset: Offset(0, 10 * scale),
          ),
        ],
      ),
      child: Image.asset(logoAsset, fit: BoxFit.contain),
    );
  }
}

/// Stadium-shaped secondary provider button matching the reference
/// `AuthSecondaryButton`.
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton._({
    required this.label,
    required this.onPressed,
    required this.google,
    this.buttonKey,
    this.scale = 1.0,
    super.key,
  });

  factory AuthSecondaryButton.google({
    required String label,
    required VoidCallback? onPressed,
    Key? buttonKey,
    double scale = 1.0,
    Key? key,
  }) => AuthSecondaryButton._(
    key: key,
    label: label,
    onPressed: onPressed,
    google: true,
    buttonKey: buttonKey,
    scale: scale,
  );

  factory AuthSecondaryButton.email({
    required String label,
    required VoidCallback? onPressed,
    Key? buttonKey,
    double scale = 1.0,
    Key? key,
  }) => AuthSecondaryButton._(
    key: key,
    label: label,
    onPressed: onPressed,
    google: false,
    buttonKey: buttonKey,
    scale: scale,
  );

  final String label;
  final VoidCallback? onPressed;
  final bool google;
  final Key? buttonKey;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final enabled = onPressed != null;

    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 52 * scale),
      ),
      child: OutlinedButton.icon(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.card,
          disabledBackgroundColor: colors.card.withValues(alpha: .55),
          foregroundColor: colors.text,
          disabledForegroundColor: colors.muted,
          side: BorderSide(color: colors.hairline),
          shape: const StadiumBorder(),
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 12 * scale,
          ),
        ),
        icon: Container(
          width: 24 * scale,
          height: 24 * scale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: google ? Colors.white : colors.accent.withValues(alpha: .12),
            border: google ? Border.all(color: colors.hairline) : null,
          ),
          child: google
              ? Text(
                  'G',
                  textScaler: TextScaler.noScaling,
                  style: GymTypography.body(
                    color: const Color(0xFF4285F4),
                    fontWeight: FontWeight.bold,
                    fontSize: 15 * scale,
                  ),
                )
              : Icon(
                  Icons.mail_outline,
                  color: colors.accent,
                  size: 15 * scale,
                ),
        ),
        label: Text(
          label,
          textAlign: TextAlign.center,
          style: GymTypography.display(
            color: enabled ? colors.text : colors.muted,
            fontSize: 15 * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: .8 * scale,
          ),
        ),
      ),
    );
  }
}

/// Hairline horizontal divider matching the reference `AuthDivider`.
class AuthDivider extends StatelessWidget {
  const AuthDivider({required this.label, this.scale = 1.0, super.key});

  final String label;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 19 * scale),
      child: Row(
        children: [
          Expanded(child: Divider(color: colors.hairline)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12 * scale),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: GymTypography.body(
                color: colors.muted,
                fontSize: 12 * scale,
                letterSpacing: 1.5 * scale,
              ),
            ),
          ),
          Expanded(child: Divider(color: colors.hairline)),
        ],
      ),
    );
  }
}

/// Footer mode-switch link matching the reference `AuthFooterLink`.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    required this.prefix,
    required this.action,
    required this.onPressed,
    this.buttonKey,
    this.scale = 1.0,
    super.key,
  });

  final String prefix;
  final String action;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return TextButton(
      key: buttonKey,
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: Size(double.infinity, math.max(48.0, 52 * scale)),
        foregroundColor: colors.muted,
      ),
      child: Text.rich(
        TextSpan(
          text: '$prefix ',
          children: [
            TextSpan(
              text: action,
              style:
                  GymTypography.body(
                    color: colors.accent,
                    fontWeight: FontWeight.w600,
                  ).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: colors.accent,
                  ),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: GymTypography.body(color: colors.muted, fontSize: 12.5 * scale),
      ),
    );
  }
}
