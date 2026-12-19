import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_workout_repository.dart';
import '../../onboarding/data/onboarding_options.dart';

const measurementUnitPreferenceKey = 'measurementUnitPreference';

bool? parseMeasurementUnitPreference(Object? value) => switch (value) {
  'kg' => false,
  'lb' => true,
  _ => null,
};

String measurementUnitPreferenceValue(bool? imperial) => switch (imperial) {
  true => 'lb',
  false => 'kg',
  null => 'auto',
};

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

  void applySavedPreference(Object? value) {
    state = parseMeasurementUnitPreference(value);
  }

  Future<void> rememberAccountPreference(String? uid, Object? value) async {
    final preference = parseMeasurementUnitPreference(value);
    state = preference;
    if (uid == null || uid.isEmpty) return;
    try {
      await ref
          .read(workoutDatabaseProvider)
          .cacheMeasurementUnit(
            uid,
            measurementUnitPreferenceValue(preference),
          );
    } catch (_) {
      // The saved account preference still applies when local storage fails.
    }
  }

  Future<String?> readCachedAccountPreference(String uid) async {
    try {
      return await ref.read(workoutDatabaseProvider).loadMeasurementUnit(uid);
    } catch (_) {
      return null;
    }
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

final useImperialUnitsProvider = Provider<bool>(
  (ref) => resolveImperialUnits(ref.watch(unitPreferenceProvider)),
);
