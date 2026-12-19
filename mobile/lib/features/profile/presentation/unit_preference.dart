import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../onboarding/data/onboarding_options.dart';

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
