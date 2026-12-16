import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../onboarding/data/onboarding_options.dart';

/// User-selected measurement unit preference.
///
/// - `null`: follow the device locale ([usesImperialUnitsForCountry]).
/// - `true`: imperial (`ft`/`in`, `lb`).
/// - `false`: metric (`cm`, `kg`).
class UnitPreferenceController extends Notifier<bool?> {
  @override
  bool? build() => null;

  void setImperial(bool imperial) {
    state = imperial;
  }

  void resetToLocale() {
    state = null;
  }
}

final unitPreferenceProvider =
    NotifierProvider<UnitPreferenceController, bool?>(
      UnitPreferenceController.new,
    );

bool resolveImperialUnits(bool? userPreference) =>
    userPreference ??
    usesImperialUnitsForCountry(
      WidgetsBinding.instance.platformDispatcher.locale.countryCode,
    );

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
