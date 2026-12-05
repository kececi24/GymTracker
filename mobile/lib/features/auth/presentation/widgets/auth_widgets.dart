import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_styles.dart';

class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({required this.compact, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: compact ? 56 : 86,
      height: compact ? 56 : 86,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: authAccent.withValues(alpha: .08),
        border: Border.all(color: authAccent.withValues(alpha: .75), width: 2),
        boxShadow: [
          BoxShadow(
            color: authAccent.withValues(alpha: .2),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 7 : 10),
        child: Image.asset(
          'assets/images/biceps_logo.webp',
          key: const ValueKey('auth-form-brand-logo'),
          fit: BoxFit.contain,
          semanticLabel: 'GymTracker biceps logo',
        ),
      ),
    ),
  );
}

class AuthHeader extends StatelessWidget {
  const AuthHeader({
    required this.isRegistering,
    required this.compact,
    super.key,
  });

  final bool isRegistering;
  final bool compact;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'GYMTRACKER',
        style: GoogleFonts.oswald(
          color: authAccent,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.9,
        ),
      ),
      const SizedBox(height: 5),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Text(
          isRegistering ? 'Create your account' : 'Welcome back',
          key: ValueKey(isRegistering),
          style: GoogleFonts.oswald(
            color: authText,
            fontSize: compact ? 32 : 38,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -.7,
          ),
        ),
      ),
      const SizedBox(height: 9),
      Text(
        isRegistering
            ? 'Build your private training space and start turning consistent effort into visible progress.'
            : 'Sign in to continue tracking every set, rep, and step of your training journey.',
        maxLines: compact ? 2 : null,
        overflow: compact ? TextOverflow.ellipsis : null,
        style: GoogleFonts.inter(
          color: authMuted,
          fontSize: compact ? 12 : 14,
          height: 1.55,
        ),
      ),
      if (!isRegistering) ...[
        SizedBox(height: compact ? 2 : 5),
        Text(
          'Plan, log, and review your training.',
          style: GoogleFonts.inter(
            color: authMuted,
            fontSize: compact ? 10 : 12,
          ),
        ),
      ],
    ],
  );
}

class AuthField extends StatelessWidget {
  const AuthField({
    required super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.validator,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autocorrect = true,
    this.autofillHints,
    this.obscureText = false,
    this.onFieldSubmitted,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final FormFieldValidator<String> validator;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool autocorrect;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final ValueChanged<String>? onFieldSubmitted;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: GoogleFonts.oswald(
          color: authMuted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.45,
        ),
      ),
      const SizedBox(height: 7),
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        textInputAction: textInputAction,
        autocorrect: autocorrect,
        autofillHints: autofillHints,
        obscureText: obscureText,
        onFieldSubmitted: onFieldSubmitted,
        validator: validator,
        style: GoogleFonts.inter(color: authText, fontSize: 14),
        cursorColor: authAccent,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(color: authMuted, fontSize: 14),
          prefixIcon: Icon(icon, color: authAccent, size: 20),
          suffixIcon: suffixIcon == null
              ? null
              : IconTheme(
                  data: const IconThemeData(color: authMuted, size: 20),
                  child: suffixIcon!,
                ),
          filled: true,
          fillColor: authCard,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 18,
          ),
          border: _border(authHairline),
          enabledBorder: _border(authHairline),
          focusedBorder: _border(authAccent, width: 1.5),
          errorBorder: _border(const Color(0xFFFF6B6B)),
          focusedErrorBorder: _border(const Color(0xFFFF6B6B), width: 1.5),
          errorStyle: GoogleFonts.inter(
            color: const Color(0xFFFF8A8A),
            fontSize: 11,
          ),
        ),
      ),
    ],
  );

  OutlineInputBorder _border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
}

class AuthErrorMessage extends StatelessWidget {
  const AuthErrorMessage({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFF6B6B).withValues(alpha: .08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFF6B6B).withValues(alpha: .25)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 18, color: Color(0xFFFF8A8A)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: GoogleFonts.inter(color: const Color(0xFFFFB0B0)),
          ),
        ),
      ],
    ),
  );
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required super.key,
    required this.label,
    required this.isBusy,
    required this.onPressed,
  });

  final String label;
  final bool isBusy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: FilledButton(
      onPressed: isBusy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: authAccent,
        disabledBackgroundColor: authAccent.withValues(alpha: .25),
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: isBusy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            )
          : Text(
              label.toUpperCase(),
              style: GoogleFonts.oswald(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: .85,
              ),
            ),
    ),
  );
}

class AuthGoogleButton extends StatelessWidget {
  const AuthGoogleButton({
    required super.key,
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: OutlinedButton.icon(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        backgroundColor: authCard,
        disabledBackgroundColor: authCard.withValues(alpha: .55),
        foregroundColor: authText,
        disabledForegroundColor: authMuted,
        side: const BorderSide(color: authHairline),
        shape: const StadiumBorder(),
      ),
      icon: Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        child: const Text(
          'G',
          style: TextStyle(
            color: Color(0xFF4285F4),
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
      ),
      label: Text(
        label.toUpperCase(),
        style: GoogleFonts.oswald(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: .8,
        ),
      ),
    ),
  );
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 19),
    child: Row(
      children: [
        Expanded(child: Divider(color: authHairline)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: TextStyle(
              color: authMuted,
              fontSize: 12,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Expanded(child: Divider(color: authHairline)),
      ],
    ),
  );
}

class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    required super.key,
    required this.prefix,
    required this.action,
    required this.enabled,
    required this.onPressed,
  });

  final String prefix;
  final String action;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: enabled ? onPressed : null,
    style: TextButton.styleFrom(
      minimumSize: const Size(double.infinity, 52),
      foregroundColor: authMuted,
    ),
    child: Text.rich(
      TextSpan(
        text: '$prefix ',
        children: [
          TextSpan(
            text: action,
            style: const TextStyle(
              color: authAccent,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: authAccent,
            ),
          ),
        ],
      ),
      style: GoogleFonts.inter(fontSize: 12),
    ),
  );
}
