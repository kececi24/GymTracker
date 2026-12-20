import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

TextStyle planDisplay(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w600,
  double? spacing,
}) => GymTypography.display(
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.gym.text,
  letterSpacing: spacing,
);

TextStyle planBody(
  BuildContext context,
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w400,
}) => GymTypography.body(
  fontSize: size,
  fontWeight: weight,
  color: color ?? context.gym.muted,
);

BoxDecoration planCard(
  BuildContext context, {
  double radius = 17,
  Color? color,
  Color? border,
}) => BoxDecoration(
  color: color ?? context.gym.card,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border ?? context.gym.hairline),
);

Widget planIconButton(
  BuildContext context,
  IconData icon,
  VoidCallback onTap, {
  Key? key,
  String? tooltip,
  bool accent = false,
  double size = 48,
}) => Tooltip(
  message: tooltip ?? '',
  child: Semantics(
    button: true,
    label: tooltip,
    excludeSemantics: tooltip != null && tooltip.isNotEmpty,
    child: InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        decoration: planCard(
          context,
          radius: 14,
          color: accent
              ? context.gym.accent.withValues(alpha: .10)
              : context.gym.card,
          border: accent
              ? context.gym.accent.withValues(alpha: .28)
              : context.gym.hairline,
        ),
        child: Icon(
          icon,
          size: 21,
          color: accent ? context.gym.accent : context.gym.text,
        ),
      ),
    ),
  ),
);
