import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/dashboard_components.dart';
import '../../../core/widgets/detail_scaffold.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../../features/progress/domain/progress_models.dart';
import '../../../features/workouts/presentation/screens/exercise_details_screen.dart';
import '../../../features/workouts/presentation/widgets/exercise_catalogue_tile.dart';
import '../widgets/target_region_components.dart';

class TargetExercisesScreen extends StatefulWidget {
  const TargetExercisesScreen({
    required this.target,
    required this.loadExercises,
    this.gender = BodyGender.male,
    super.key,
  });

  final BodyMapGroup target;
  final Future<List<Map<String, dynamic>>> Function() loadExercises;
  final BodyGender gender;

  @override
  State<TargetExercisesScreen> createState() => _TargetExercisesScreenState();
}

class _TargetExercisesScreenState extends State<TargetExercisesScreen> {
  late Future<List<Map<String, dynamic>>> _exercises = Future.sync(
    widget.loadExercises,
  );

  void _retry() {
    setState(() {
      _exercises = Future.sync(widget.loadExercises);
    });
  }

  void _openExercise(Map<String, dynamic> exercise) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ExerciseDetailsScreen(exercise: exercise),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return HomeWidgetDetailScaffold(
      screenKey: const Key('target-exercises-screen'),
      backKey: const Key('target-exercises-back'),
      backTooltip: 'Back to muscle map',
      headerLabel: 'Muscle focus',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TargetRegionSummaryCard(target: widget.target, gender: widget.gender),
          const SizedBox(height: 20),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _exercises,
            builder: (context, snapshot) {
              final exercises = snapshot.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DashboardSectionLabel(
                    label: 'Primary target exercises',
                    trailing: exercises == null
                        ? null
                        : Text(
                            '${exercises.length}',
                            style: GymTypography.display(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.accent,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  if (snapshot.connectionState != ConnectionState.done)
                    const DashboardCard(
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Loading exercises',
                        ),
                      ),
                    )
                  else if (snapshot.hasError)
                    DashboardCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Could not load exercises.',
                            style: GymTypography.body(color: colors.text),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            key: const Key('target-exercises-retry'),
                            onPressed: _retry,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (exercises == null || exercises.isEmpty)
                    DashboardCard(
                      child: Text(
                        'No reviewed exercises for this target.',
                        style: GymTypography.body(color: colors.muted),
                      ),
                    )
                  else
                    for (final exercise in exercises)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ExerciseCatalogueTile(
                          key: Key(
                            'target-exercise-${exercise['id'] ?? exercise['name'] ?? 'Exercise'}',
                          ),
                          exercise: exercise,
                          onTap: () => _openExercise(exercise),
                        ),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
