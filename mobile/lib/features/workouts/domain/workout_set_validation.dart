import '../../profile/domain/weight_formatters.dart';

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

const workoutMaxRepetitions = 500;
const workoutMaxLoadKg = 1000.0;

bool _isValidRepetitionCount(int count) =>
    count >= 1 && count <= workoutMaxRepetitions;

bool isValidWorkoutSet(int repetitions, double? loadKg) =>
    _isValidRepetitionCount(repetitions) &&
    (loadKg == null ||
        loadKg.isFinite &&
            loadKg >= 0 &&
            loadKg <= workoutMaxLoadKg &&
            roundWeightToStoragePrecision(loadKg) == loadKg);

final RegExp _loadDecimalRegex = RegExp(r'^\d+(?:\.\d{1,2})?$');

/// Validates repetitions and optional load text against the backend contract
/// (`1 <= repetitions <= 500`, blank or finite `0 <= loadKg <= 1000` with at
/// most two decimal places).
WorkoutSetValidationResult validateWorkoutSetInput(
  String repsText,
  String loadText, {
  bool isBodyweight = false,
  bool imperial = false,
  double? initialLoadKg,
}) {
  final trimmedReps = repsText.trim();
  int? repetitions;
  String? repsError;
  if (trimmedReps.isEmpty) {
    repsError = 'Enter repetitions (1–500).';
  } else {
    final parsed = int.tryParse(trimmedReps, radix: 10);
    if (parsed == null || !_isValidRepetitionCount(parsed)) {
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
      final limit = weightLimitLabel(workoutMaxLoadKg, imperial: imperial);
      final max = double.parse(
        formatWeightInput(workoutMaxLoadKg, imperial: imperial),
      );
      if (parsed == null || !parsed.isFinite) {
        loadError = 'Enter a valid load from 0 to $limit.';
      } else if (parsed < 0 || parsed > max) {
        loadError = 'Load must be between 0 and $limit.';
      } else if (!_loadDecimalRegex.hasMatch(trimmedLoad)) {
        loadError = 'Use up to 2 decimal places (0–$limit).';
      } else if (initialLoadKg != null &&
          trimmedLoad == formatWeightInput(initialLoadKg, imperial: imperial)) {
        loadKg = initialLoadKg;
      } else {
        loadKg = roundWeightToStoragePrecision(
          weightFromDisplay(parsed, imperial: imperial),
        );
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
