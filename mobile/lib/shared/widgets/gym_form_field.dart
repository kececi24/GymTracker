import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

/// Reference-styled labeled form field backed by [TextFormField] so existing
/// form validation and controllers work without changing auth logic.
class GymFormField extends StatelessWidget {
  const GymFormField({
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
