import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';

/// Shared hero gradient, radial accent glow, and fine grid backdrop for auth
/// screens, matching the Flutter visual reference.
class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({required this.scale, required this.child, super.key});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.heroStart, colors.heroEnd],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: -90 * scale,
            right: -30 * scale,
            bottom: -170 * scale,
            height: 420 * scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    colors.accent.withValues(alpha: .23),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _AuthGridPainter(colors.accent, scale)),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _AuthGridPainter extends CustomPainter {
  const _AuthGridPainter(this.color, this.scale);

  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .035)
      ..strokeWidth = 1;
    final step = math.max(24.0, 38.0 * scale);
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuthGridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.scale != scale;
}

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

/// Reference-styled labeled form field backed by [TextFormField] so existing
/// form validation and controllers work without changing auth logic.
class AuthField extends StatelessWidget {
  const AuthField({
    required this.label,
    required this.icon,
    required this.controller,
    this.hint,
    this.fieldKey,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autocorrect = true,
    this.obscureText = false,
    this.autofillHints,
    this.onChanged,
    this.onFieldSubmitted,
    this.validator,
    this.suffix,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final IconData icon;
  final TextEditingController controller;
  final String? hint;
  final Key? fieldKey;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool autocorrect;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;
  final Widget? suffix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;
    final radius = BorderRadius.circular(16 * scale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GymTypography.display(
            color: colors.muted,
            fontSize: 12 * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.45 * scale,
          ),
        ),
        SizedBox(height: 7 * scale),
        TextFormField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          autocorrect: autocorrect,
          obscureText: obscureText,
          autofillHints: autofillHints,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          cursorColor: colors.accent,
          style: GymTypography.body(fontSize: 14 * scale, color: colors.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GymTypography.body(
              fontSize: 14 * scale,
              color: colors.muted,
            ),
            filled: true,
            fillColor: colors.card,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 15 * scale,
              vertical: 18 * scale,
            ),
            prefixIcon: Padding(
              padding: EdgeInsets.only(left: 15 * scale, right: 12 * scale),
              child: Icon(icon, color: colors.accent, size: 20 * scale),
            ),
            prefixIconConstraints: BoxConstraints(
              minWidth: 47 * scale,
              minHeight: 20 * scale,
            ),
            suffixIcon: suffix == null
                ? null
                : Padding(
                    padding: EdgeInsets.only(right: 4 * scale),
                    child: IconTheme(
                      data: IconThemeData(
                        color: colors.muted,
                        size: 20 * scale,
                      ),
                      child: suffix!,
                    ),
                  ),
            border: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.hairline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(
                color: colors.accent.withValues(alpha: .8),
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: errorColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: errorColor, width: 1.5),
            ),
            errorMaxLines: 2,
            errorStyle: GymTypography.body(
              color: errorColor,
              fontSize: 12 * scale,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Stadium-shaped primary CTA button matching the reference `AuthPrimaryButton`.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.isLoading = false,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool isLoading;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 52 * scale),
      ),
      child: FilledButton(
        key: buttonKey,
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.accent,
          disabledBackgroundColor: colors.accent.withValues(alpha: .25),
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          elevation: 0,
          shadowColor: colors.accent,
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 12 * scale,
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                textAlign: TextAlign.center,
                style: GymTypography.display(
                  color: Colors.white,
                  fontSize: 15 * scale,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .85 * scale,
                ),
              ),
      ),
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
          Flexible(
            child: Padding(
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
