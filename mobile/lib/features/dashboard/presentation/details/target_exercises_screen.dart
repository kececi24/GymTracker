import 'package:flutter/material.dart';

import '../../../history/progress_formatters.dart';
import '../../../history/progress_repository.dart';
import '../../../workouts/exercise_details_screen.dart';
import '../widgets/body_map_visual.dart';

class TargetExercisesScreen extends StatefulWidget {
  const TargetExercisesScreen({
    required this.target,
    required this.loadExercises,
    super.key,
  });

  final BodyMapGroup target;
  final Future<List<Map<String, dynamic>>> Function() loadExercises;

  @override
  State<TargetExercisesScreen> createState() => _TargetExercisesScreenState();
}

class _TargetExercisesScreenState extends State<TargetExercisesScreen> {
  late var _exercises = Future.sync(widget.loadExercises);

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    return Scaffold(
      appBar: AppBar(title: Text(target.label)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _exercises,
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${formatSetCount(target.sets)} this week · ${BodyMapVisual.statusLabel(target.status)}',
            ),
            const SizedBox(height: 18),
            Text(
              'Primary target exercises',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (snapshot.connectionState != ConnectionState.done)
              const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading exercises',
                ),
              )
            else if (snapshot.hasError)
              ListTile(
                title: const Text('Could not load exercises.'),
                trailing: TextButton(
                  onPressed: () {
                    setState(() {
                      _exercises = Future.sync(widget.loadExercises);
                    });
                  },
                  child: const Text('Retry'),
                ),
              )
            else if (snapshot.data!.isEmpty)
              const Text('No reviewed exercises for this target.')
            else
              for (final exercise in snapshot.data!)
                ListTile(
                  title: Text(exercise['name'] as String),
                  subtitle: Text(exercise['defaultEquipment'] as String),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ExerciseDetailsScreen(exercise: exercise),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
