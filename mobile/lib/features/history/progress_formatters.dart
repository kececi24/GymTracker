import 'dart:math' as math;

/// Result of validating a workout set's repetitions and optional load inputs.
class WorkoutSetValidationResult {
  const WorkoutSetValidationResult({
    this.repetitions,
    this.loadKg,
    this.repsError,
    this.loadError,
  });

  final int? repetitions;
  final double? loadKg;
  final String? repsError;
  final String? loadError;

  bool get isValid =>
      repsError == null && loadError == null && repetitions != null;
}

final RegExp _trailingZerosRegex = RegExp(r'0+$');
final RegExp _trailingDotRegex = RegExp(r'\.$');
final RegExp _loadDecimalRegex = RegExp(r'^\d+(?:\.\d{1,2})?$');
final RegExp _slugSeparatorRegex = RegExp(r'[-_\s]+');

/// Formats a numeric progress value with up to 2 decimal places, trimming
/// trailing zeros and normalizing near-zero values (including `-0`) to `'0'`.
String formatProgressDecimal(double value) {
  if (!value.isFinite || value.abs() < 0.005) return '0';
  final fixed = value.toStringAsFixed(2);
  return fixed
      .replaceFirst(_trailingZerosRegex, '')
      .replaceFirst(_trailingDotRegex, '');
}

/// Formats a signed progress delta with an explicit `'+'` or `'-'` prefix and
/// optional [unit] suffix (for example `'-0.5 kg'`, `'+2.25 kg'`, `'0 kg'`).
String formatSignedProgressDelta(double delta, [String unit = '']) {
  if (!delta.isFinite || delta.abs() < 0.005) return '0$unit';
  final magnitude = formatProgressDecimal(delta.abs());
  return delta > 0 ? '+$magnitude$unit' : '-$magnitude$unit';
}

/// Formats a Y-axis value compactly (`15000` -> `'15k'`, `12500` -> `'12.5k'`)
/// or as an integer when [integerOnly] is `true`.
String formatCompactAxisValue(double value, {bool integerOnly = false}) {
  if (!value.isFinite || value.abs() < 0.005) return '0';
  final sign = value < 0 ? '-' : '';
  final abs = value.abs();
  if (abs >= 1000000) {
    final millions = abs / 1000000;
    final formatted = millions >= 100
        ? millions.round().toString()
        : formatProgressDecimal((millions * 10).round() / 10);
    return '$sign${formatted}M';
  }
  if (abs >= 1000) {
    final thousands = abs / 1000;
    final formatted = thousands >= 100
        ? thousands.round().toString()
        : formatProgressDecimal((thousands * 10).round() / 10);
    return '$sign${formatted}k';
  }
  if (integerOnly) return '$sign${abs.round()}';
  return formatProgressDecimal(value);
}

/// Computes strictly increasing, deduplicated Y-axis ticks starting at `0` for
/// non-negative series up to [maxValue].
List<double> computeNiceYAxisTicks(
  double maxValue, {
  bool integerOnly = false,
  int targetSteps = 2,
}) {
  final steps = math.max(1, targetSteps);
  if (!maxValue.isFinite || maxValue <= 0) {
    return const [0, 1];
  }
  if (integerOnly && maxValue <= 1) {
    return const [0, 1];
  }

  final rawStep = maxValue / steps;
  final step = _niceStep(
    rawStep,
    integerOnly: integerOnly,
    minStep: integerOnly ? 1.0 : 0.01,
  );
  final tickCount = math.max(1, (maxValue / step).ceil());
  return [for (var i = 0; i <= tickCount; i++) _cleanTick(i * step)];
}

/// Computes strictly increasing, deduplicated Y-axis ticks spanning
/// `[minValue, maxValue]`, clamping the floor to `0` when `minValue >= 0`.
List<double> computeRangeYAxisTicks(
  double minValue,
  double maxValue, {
  bool integerOnly = false,
  int targetSteps = 3,
}) {
  if (!minValue.isFinite || !maxValue.isFinite) {
    return const [0, 1];
  }
  final lo = math.min(minValue, maxValue);
  final hi = math.max(minValue, maxValue);
  final steps = math.max(1, targetSteps);

  late final double paddedLo;
  late final double paddedHi;
  if (lo == hi) {
    if (lo == 0) return const [0, 1];
    final pad = integerOnly
        ? math.max(1.0, (lo.abs() * 0.1).ceilToDouble())
        : math.max(1.0, lo.abs() * 0.1);
    paddedLo = lo >= 0 ? math.max(0.0, lo - pad) : lo - pad;
    paddedHi = hi + pad;
  } else {
    paddedLo = lo;
    paddedHi = hi;
  }

  final rawStep = (paddedHi - paddedLo) / steps;
  final step = _niceStep(
    rawStep,
    integerOnly: integerOnly,
    minStep: integerOnly ? 1.0 : 0.01,
  );

  var niceMin = (paddedLo / step).floor() * step;
  if (lo >= 0 && niceMin < 0) niceMin = 0;
  var niceMax = (paddedHi / step).ceil() * step;
  if (niceMax <= niceMin) niceMax = niceMin + step;

  final count = math.max(1, ((niceMax - niceMin) / step).round());
  final ticks = <double>[];
  for (var i = 0; i <= count; i++) {
    final tick = _cleanTick(niceMin + i * step);
    if (ticks.isEmpty || tick > ticks.last + 1e-9) {
      ticks.add(tick);
    }
  }
  if (ticks.length < 2) {
    return [_cleanTick(niceMin), _cleanTick(niceMin + step)];
  }
  return ticks;
}

/// Returns a collision-free X-axis label stride for [count] slots.
///
/// Always uses stride `1` for `<= 8` labels and at least `2` for `> 8` labels,
/// and widens automatically when [availableWidth] and [minLabelWidth] cannot
/// fit that many labels cleanly.
int xAxisLabelStride(
  int count, {
  double? availableWidth,
  double minLabelWidth = 36,
}) {
  if (count <= 1) return 1;
  final countStride = count > 8 ? 2 : 1;
  if (availableWidth == null || availableWidth <= 0 || minLabelWidth <= 0) {
    return countStride;
  }
  final maxLabels = math.max(1, (availableWidth / minLabelWidth).floor());
  final widthStride = (count / maxLabels).ceil();
  return math.max(countStride, widthStride);
}

/// Formats a set count with correct singular/plural grammar.
String formatSetCount(int count) => count == 1 ? '1 set' : '$count sets';

/// Formats a workout set load (`'Bodyweight'` when `null`, otherwise exact kg).
String formatSetLoad(double? loadKg) =>
    loadKg == null ? 'Bodyweight' : '${formatProgressDecimal(loadKg)} kg';

/// Resolves a human-readable exercise name from [knownLabels] when available,
/// falling back to title-casing hyphen/underscore-separated slugs.
String formatExerciseDisplayName(
  String exerciseId, [
  Map<String, String> knownLabels = const {},
]) {
  final trimmed = exerciseId.trim();
  final known = knownLabels[trimmed] ?? knownLabels[exerciseId];
  if (known != null && known.trim().isNotEmpty) {
    return known.trim();
  }
  final words = trimmed
      .split(_slugSeparatorRegex)
      .where((token) => token.isNotEmpty)
      .map(
        (token) =>
            '${token[0].toUpperCase()}${token.substring(1).toLowerCase()}',
      )
      .toList();
  return words.isEmpty ? exerciseId : words.join(' ');
}

/// Validates repetitions and optional load text against the backend contract
/// (`1 <= repetitions <= 500`, blank or finite `0 <= loadKg <= 1000` with at
/// most two decimal places).
WorkoutSetValidationResult validateWorkoutSetInput(
  String repsText,
  String loadText, {
  bool isBodyweight = false,
}) {
  final trimmedReps = repsText.trim();
  int? repetitions;
  String? repsError;
  if (trimmedReps.isEmpty) {
    repsError = 'Enter repetitions (1–500).';
  } else {
    final parsed = int.tryParse(trimmedReps, radix: 10);
    if (parsed == null || parsed < 1 || parsed > 500) {
      repsError = 'Enter a whole number from 1 to 500.';
    } else {
      repetitions = parsed;
    }
  }

  double? loadKg;
  String? loadError;
  if (!isBodyweight) {
    final trimmedLoad = loadText.trim();
    if (trimmedLoad.isNotEmpty) {
      final parsed = double.tryParse(trimmedLoad);
      if (parsed == null || !parsed.isFinite) {
        loadError = 'Enter a valid load from 0 to 1000 kg.';
      } else if (parsed < 0 || parsed > 1000) {
        loadError = 'Load must be between 0 and 1000 kg.';
      } else if (!_loadDecimalRegex.hasMatch(trimmedLoad)) {
        loadError = 'Use up to 2 decimal places (0–1000 kg).';
      } else {
        loadKg = parsed;
      }
    }
  }

  return WorkoutSetValidationResult(
    repetitions: repetitions,
    loadKg: loadKg,
    repsError: repsError,
    loadError: loadError,
  );
}

double _niceStep(
  double rawStep, {
  required bool integerOnly,
  required double minStep,
}) {
  final clamped = math.max(rawStep, minStep);
  final exponent = (math.log(clamped) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final normalized = clamped / magnitude;

  if (integerOnly && magnitude < 10) {
    final rounded = clamped.ceilToDouble();
    if (rounded <= 5) return rounded;
    return 10.0;
  }

  final double niceFactor;
  if (normalized <= 1.0) {
    niceFactor = 1.0;
  } else if (normalized <= 2.0) {
    niceFactor = 2.0;
  } else if (normalized <= 2.5) {
    niceFactor = 2.5;
  } else if (normalized <= 5.0) {
    niceFactor = 5.0;
  } else {
    niceFactor = 10.0;
  }
  return math.max(minStep, niceFactor * magnitude);
}

double _cleanTick(double value) {
  if (value.abs() < 1e-9) return 0;
  return double.parse(value.toStringAsPrecision(10));
}
