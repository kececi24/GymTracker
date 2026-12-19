String _formatTrimmedNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

/// Formats a weight load stored in kilograms for display in metric (`kg`) or
/// imperial (`lb`).
String formatWeightLoad(double kg, {required bool imperial}) {
  if (!imperial) {
    return '${_formatTrimmedNumber(kg)} kg';
  }
  final pounds = ((kg * 2.20462) * 10).round() / 10;
  return '${_formatTrimmedNumber(pounds)} lb';
}
