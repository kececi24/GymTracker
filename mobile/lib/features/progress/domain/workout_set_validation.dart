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

final RegExp _loadDecimalRegex = RegExp(r'^\d+(?:\.\d{1,2})?$');

/// Validates repetitions and optional load text against the backend contract
/// (`1 <= repetitions <= 500`, blank or finite `0 <= loadKg <= 1000` with at
/// most two decimal places).
WorkoutSetValidationResult validateWorkoutSetInput(
  String repsText,
  String loadText, {
  bool isBodyweight = false,
}) {
  final trimmedReps = repsText.trim();
  int? repetitions;
  String? repsError;
  if (trimmedReps.isEmpty) {
    repsError = 'Enter repetitions (1–500).';
  } else {
    final parsed = int.tryParse(trimmedReps, radix: 10);
    if (parsed == null || parsed < 1 || parsed > 500) {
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
      if (parsed == null || !parsed.isFinite) {
        loadError = 'Enter a valid load from 0 to 1000 kg.';
      } else if (parsed < 0 || parsed > 1000) {
        loadError = 'Load must be between 0 and 1000 kg.';
      } else if (!_loadDecimalRegex.hasMatch(trimmedLoad)) {
        loadError = 'Use up to 2 decimal places (0–1000 kg).';
      } else {
        loadKg = parsed;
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
