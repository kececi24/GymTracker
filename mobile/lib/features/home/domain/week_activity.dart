import 'package:flutter/foundation.dart';

@immutable
class WeekActivity {
  const WeekActivity({required this.label, required this.percent});

  final String label;
  final double percent;
}
