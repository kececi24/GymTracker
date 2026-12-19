String _formatTrimmedNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

/// Converts stored kilograms to the selected display unit (one decimal in lb).
double weightForDisplay(double kg, {required bool imperial}) =>
    imperial ? ((kg * 2.20462) * 10).round() / 10 : kg;

/// Formats a weight load stored in kilograms for display in metric (`kg`) or
/// imperial (`lb`).
String formatWeightLoad(double kg, {required bool imperial}) {
  final value = weightForDisplay(kg, imperial: imperial);
  return '${_formatTrimmedNumber(value)} ${imperial ? 'lb' : 'kg'}';
}
