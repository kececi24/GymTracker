String formatCompactVolume(double value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}
