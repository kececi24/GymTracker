import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/widgets/set_count_label.dart';
import 'package:gymtracker/features/workouts/domain/workout_set_validation.dart';
import 'package:gymtracker/features/progress/presentation/progress_formatters.dart';

void main() {
  group('formatProgressDecimal', () {
    test('trims trailing zeros and preserves up to two decimals', () {
      expect(formatProgressDecimal(80.0), '80');
      expect(formatProgressDecimal(62.5), '62.5');
      expect(formatProgressDecimal(62.25), '62.25');
      expect(formatProgressDecimal(-62.5), '-62.5');
      expect(formatProgressDecimal(-0.5), '-0.5');
    });

    test('normalizes negative zero, near-zero, and non-finite values to 0', () {
      expect(formatProgressDecimal(-0.0), '0');
      expect(formatProgressDecimal(0.0), '0');
      expect(formatProgressDecimal(-0.001), '0');
      expect(formatProgressDecimal(0.004), '0');
      expect(formatProgressDecimal(double.nan), '0');
      expect(formatProgressDecimal(double.infinity), '0');
      expect(formatProgressDecimal(double.negativeInfinity), '0');
    });
  });

  group('formatSignedProgressDelta', () {
    test('preserves signs for positive and fractional negative deltas', () {
      expect(formatSignedProgressDelta(2.5, ' kg'), '+2.5 kg');
      expect(formatSignedProgressDelta(-0.5, ' kg'), '-0.5 kg');
      expect(formatSignedProgressDelta(-2.25, 'kg'), '-2.25kg');
      expect(formatSignedProgressDelta(10.0, ' reps'), '+10 reps');
    });

    test('omits sign for zero, near-zero, and non-finite deltas', () {
      expect(formatSignedProgressDelta(0.0, ' kg'), '0 kg');
      expect(formatSignedProgressDelta(-0.0, ' kg'), '0 kg');
      expect(formatSignedProgressDelta(-0.001), '0');
      expect(formatSignedProgressDelta(-0.001, ' kg'), '0 kg');
      expect(formatSignedProgressDelta(double.nan, ' kg'), '0 kg');
    });
  });

  group('formatCompactAxisValue', () {
    test('formats zero, thousands, millions, and integers cleanly', () {
      expect(formatCompactAxisValue(0), '0');
      expect(formatCompactAxisValue(-0.0), '0');
      expect(formatCompactAxisValue(double.nan), '0');
      expect(formatCompactAxisValue(15000), '15k');
      expect(formatCompactAxisValue(12500), '12.5k');
      expect(formatCompactAxisValue(1000), '1k');
      expect(formatCompactAxisValue(1500000), '1.5M');
      expect(formatCompactAxisValue(3.4, integerOnly: true), '3');
      expect(formatCompactAxisValue(1.0, integerOnly: true), '1');
      expect(formatCompactAxisValue(15000, integerOnly: true), '15k');
    });
  });

  group('computeNiceYAxisTicks', () {
    test(
      'returns distinct strictly increasing ticks for zero and non-finite max',
      () {
        for (final maxValue in [0.0, -5.0, double.nan, double.infinity]) {
          final ticks = computeNiceYAxisTicks(maxValue);
          expect(ticks, const [0, 1]);
          expect(ticks.toSet().length, ticks.length);
        }
      },
    );

    test('returns distinct integer ticks for maxValue = 1', () {
      final ticks = computeNiceYAxisTicks(1, integerOnly: true);
      expect(ticks, const [0, 1]);
      expect(ticks.toSet().length, ticks.length);
    });

    test('returns distinct nicely spaced ticks for large volumes', () {
      final ticks = computeNiceYAxisTicks(15000);
      expect(ticks.first, 0);
      expect(ticks.last, greaterThanOrEqualTo(15000));
      expect(ticks.length, greaterThanOrEqualTo(2));
      for (var i = 1; i < ticks.length; i++) {
        expect(ticks[i], greaterThan(ticks[i - 1]));
      }
    });

    test(
      'returns strictly increasing integer ticks for small session counts',
      () {
        final ticks = computeNiceYAxisTicks(3, integerOnly: true);
        expect(ticks.first, 0);
        expect(ticks.last, greaterThanOrEqualTo(3));
        for (final tick in ticks) {
          expect(tick, tick.roundToDouble());
        }
        for (var i = 1; i < ticks.length; i++) {
          expect(ticks[i], greaterThan(ticks[i - 1]));
        }
      },
    );
  });

  group('computeRangeYAxisTicks', () {
    test('handles equal min and max values without duplicate ticks', () {
      expect(computeRangeYAxisTicks(0, 0), const [0, 1]);

      final positiveFlat = computeRangeYAxisTicks(80, 80);
      expect(positiveFlat.length, greaterThanOrEqualTo(2));
      expect(positiveFlat.first, greaterThanOrEqualTo(0));
      expect(positiveFlat.first, lessThan(80));
      expect(positiveFlat.last, greaterThan(80));
      for (var i = 1; i < positiveFlat.length; i++) {
        expect(positiveFlat[i], greaterThan(positiveFlat[i - 1]));
      }
    });

    test(
      'covers positive and fractional ranges with strictly increasing ticks',
      () {
        final positive = computeRangeYAxisTicks(60, 85);
        expect(positive.first, greaterThanOrEqualTo(0));
        expect(positive.first, lessThanOrEqualTo(60));
        expect(positive.last, greaterThanOrEqualTo(85));
        for (var i = 1; i < positive.length; i++) {
          expect(positive[i], greaterThan(positive[i - 1]));
        }

        final fractional = computeRangeYAxisTicks(62.0, 62.5);
        expect(fractional.first, lessThanOrEqualTo(62.0));
        expect(fractional.last, greaterThanOrEqualTo(62.5));
        for (var i = 1; i < fractional.length; i++) {
          expect(fractional[i], greaterThan(fractional[i - 1]));
        }
      },
    );

    test('respects integerOnly and non-finite guards', () {
      final integerTicks = computeRangeYAxisTicks(10, 14, integerOnly: true);
      expect(integerTicks.first, lessThanOrEqualTo(10));
      expect(integerTicks.last, greaterThanOrEqualTo(14));
      for (final tick in integerTicks) {
        expect(tick, tick.roundToDouble());
      }
      expect(computeRangeYAxisTicks(double.nan, 10), const [0, 1]);
    });
  });

  group('xAxisLabelStride', () {
    test('computes collision-free strides for 4, 8, and 12 weeks', () {
      expect(xAxisLabelStride(4, availableWidth: 320), 1);
      expect(xAxisLabelStride(4, availableWidth: 80), 2);

      expect(xAxisLabelStride(8, availableWidth: 320), 1);
      expect(xAxisLabelStride(8, availableWidth: 120), 3);

      expect(xAxisLabelStride(12, availableWidth: 600), 2);
      expect(xAxisLabelStride(12, availableWidth: 144), 3);
      expect(xAxisLabelStride(12), 2);
      expect(xAxisLabelStride(1, availableWidth: 20), 1);
    });
  });

  group('formatSetCount', () {
    test('uses singular for 1 and plural otherwise', () {
      expect(formatSetCount(0), '0 sets');
      expect(formatSetCount(1), '1 set');
      expect(formatSetCount(3), '3 sets');
    });
  });

  group('formatSetLoad', () {
    test(
      'formats null as Bodyweight and numeric loads without trailing zeros',
      () {
        expect(formatSetLoad(null), 'Bodyweight');
        expect(formatSetLoad(0), '0 kg');
        expect(formatSetLoad(62.25), '62.25 kg');
        expect(formatSetLoad(80.0), '80 kg');
      },
    );
  });

  group('formatExerciseDisplayName', () {
    test('prefers known label map and falls back to title-cased slug', () {
      expect(
        formatExerciseDisplayName('barbell-bench-press', const {
          'barbell-bench-press': 'Bench Press',
        }),
        'Bench Press',
      );
      expect(
        formatExerciseDisplayName('barbell-bench-press'),
        'Barbell Bench Press',
      );
      expect(
        formatExerciseDisplayName('incline_dumbbell_press'),
        'Incline Dumbbell Press',
      );
    });
  });

  group('validateWorkoutSetInput', () {
    test('rejects invalid loads and repetitions', () {
      for (final badLoad in [
        'NaN',
        'Infinity',
        '-Infinity',
        '-1',
        '1000.01',
        '62.125',
        '1e2',
      ]) {
        final result = validateWorkoutSetInput('10', badLoad);
        expect(result.isValid, isFalse, reason: 'Expected $badLoad to fail');
        expect(result.loadError, isNotNull);
        expect(result.repsError, isNull);
      }

      for (final badReps in [
        '',
        '0',
        '-3',
        '501',
        'abc',
        '5.5',
        '0x10',
        '0X10',
      ]) {
        final result = validateWorkoutSetInput(badReps, '60');
        expect(result.isValid, isFalse, reason: 'Expected $badReps to fail');
        expect(result.repsError, isNotNull);
        expect(result.loadError, isNull);
      }
    });

    test('accepts valid repetitions and bodyweight or decimal loads', () {
      final minRepsBodyweight = validateWorkoutSetInput('1', '');
      expect(minRepsBodyweight.isValid, isTrue);
      expect(minRepsBodyweight.repetitions, 1);
      expect(minRepsBodyweight.loadKg, isNull);

      final maxRepsZeroLoad = validateWorkoutSetInput('500', '0');
      expect(maxRepsZeroLoad.isValid, isTrue);
      expect(maxRepsZeroLoad.repetitions, 500);
      expect(maxRepsZeroLoad.loadKg, 0);

      for (final (loadText, expected) in const [
        ('62.5', 62.5),
        ('62.25', 62.25),
        ('1000', 1000.0),
      ]) {
        final result = validateWorkoutSetInput('8', loadText);
        expect(result.isValid, isTrue, reason: 'Expected $loadText to pass');
        expect(result.repetitions, 8);
        expect(result.loadKg, expected);
      }

      final explicitBodyweight = validateWorkoutSetInput(
        '12',
        'invalid',
        isBodyweight: true,
      );
      expect(explicitBodyweight.isValid, isTrue);
      expect(explicitBodyweight.loadKg, isNull);
    });
  });
}
