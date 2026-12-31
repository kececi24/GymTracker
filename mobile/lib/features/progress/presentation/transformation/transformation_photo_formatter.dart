import 'package:flutter/material.dart';

String formatPhotoNumber(num value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String formatSignedPhotoNumber(num value) =>
    '${value > 0 ? '+' : ''}${formatPhotoNumber(value)}';

/// Check-ins are displayed as local calendar dates, not elapsed 24-hour periods.
int photoCalendarDaysBetween(DateTime first, DateTime second) {
  DateTime day(DateTime instant) {
    final local = instant.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  return day(second).difference(day(first)).inDays.abs();
}

String formatShortPhotoDate(DateTime instant) {
  final date = instant.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final yr = (date.year % 100).toString().padLeft(2, '0');
  return '${months[date.month - 1]} ${date.day}, $yr';
}

/// 3-mode lighting presets mirroring `gymvia-rive`'s Transformation Studio.
enum TransformationLighting {
  natural('Natural'),
  bright('Bright'),
  studioPlus('Studio+');

  const TransformationLighting(this.label);

  final String label;

  TransformationLighting get next => switch (this) {
    TransformationLighting.natural => TransformationLighting.bright,
    TransformationLighting.bright => TransformationLighting.studioPlus,
    TransformationLighting.studioPlus => TransformationLighting.natural,
  };

  bool get isEnhanced => this != TransformationLighting.natural;

  /// Returns a 4x5 color filter matrix tuned for clear physique comparison.
  ColorFilter? get colorFilter => switch (this) {
    TransformationLighting.natural => null,
    TransformationLighting.bright => const ColorFilter.matrix(<double>[
      1.15,
      0,
      0,
      0,
      8,
      0,
      1.15,
      0,
      0,
      8,
      0,
      0,
      1.15,
      0,
      8,
      0,
      0,
      0,
      1,
      0,
    ]),
    TransformationLighting.studioPlus => const ColorFilter.matrix(<double>[
      1.18,
      0,
      0,
      0,
      -10,
      0,
      1.18,
      0,
      0,
      -10,
      0,
      0,
      1.18,
      0,
      -10,
      0,
      0,
      0,
      1,
      0,
    ]),
  };
}
