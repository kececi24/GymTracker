const poundsPerKilogram = 2.20462262185;

String weightUnit({required bool imperial}) => imperial ? 'lb' : 'kg';

String volumeUnit({required bool imperial}) =>
    '${weightUnit(imperial: imperial)}·reps';

String weightLimitLabel(num maxKg, {required bool imperial}) =>
    '${formatWeightInput(maxKg, imperial: imperial)} ${weightUnit(imperial: imperial)}';

/// Also converts resistance volume because repetitions are unitless.
double weightForDisplay(num kg, {required bool imperial}) =>
    imperial ? kg * poundsPerKilogram : kg.toDouble();

double weightFromDisplay(num value, {required bool imperial}) =>
    imperial ? value / poundsPerKilogram : value.toDouble();

double roundWeightToStoragePrecision(double kg) => (kg * 100).round() / 100;

String formatWeightNumber(double value, {int decimals = 2}) {
  final text = value.toStringAsFixed(decimals);
  return decimals == 0 ? text : text.replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatWeightInput(num kg, {required bool imperial}) =>
    formatWeightNumber(weightForDisplay(kg, imperial: imperial));

String formatWeightLoad(num kg, {required bool imperial}) =>
    '${formatWeightNumber(weightForDisplay(kg, imperial: imperial), decimals: imperial ? 1 : 2)} ${weightUnit(imperial: imperial)}';
