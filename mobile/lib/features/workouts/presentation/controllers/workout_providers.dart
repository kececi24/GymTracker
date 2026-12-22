import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api_shared_program_repository.dart';
import '../../data/api_workout_library_repository.dart';
import '../../data/local_workout_session_repository.dart';
import '../../data/workout_repository.dart';
import '../../domain/live_workout.dart';
import '../../domain/shared_programs.dart';
import '../../domain/workout_library_repository.dart';

final workoutLibraryRepositoryProvider = Provider<WorkoutLibraryRepository>(
  (ref) => ApiWorkoutLibraryRepository(ref.watch(workoutRepositoryProvider)),
);

final workoutSessionRepositoryProvider = Provider<WorkoutSessionRepository>(
  (ref) => LocalWorkoutSessionRepository(ref.watch(workoutRepositoryProvider)),
);

final sharedProgramRepositoryProvider = Provider<SharedProgramRepository>(
  (ref) => ApiSharedProgramRepository(ref.watch(workoutRepositoryProvider)),
);
