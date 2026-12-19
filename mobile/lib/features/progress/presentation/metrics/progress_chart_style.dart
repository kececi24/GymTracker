import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

BoxDecoration progressChartDecoration(GymColors colors, double radius) =>
    BoxDecoration(
      color: colors.card,
      border: Border.all(color: colors.hairline),
      borderRadius: BorderRadius.circular(radius),
    );

TextStyle progressChartLabel(GymColors colors) => GymTypography.display(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  letterSpacing: .8,
  color: colors.muted,
);
