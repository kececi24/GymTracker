import 'package:flutter/material.dart';

class ExerciseDetailsScreen extends StatelessWidget {
  const ExerciseDetailsScreen({required this.exercise, super.key});

  final Map<String, dynamic> exercise;

  @override
  Widget build(BuildContext context) {
    final target = exercise['primaryTarget'] as Map?;
    final steps = (exercise['instructions'] as List? ?? const [])
        .whereType<String>();
    final properties = [
      target?['label'],
      exercise['defaultEquipment'],
      exercise['difficulty'],
    ].whereType<String>();

    return Scaffold(
      appBar: AppBar(title: Text(exercise['name'] as String)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(properties.join(' · ')),
          const SizedBox(height: 20),
          Text('Instructions', style: Theme.of(context).textTheme.titleLarge),
          if (steps.isEmpty)
            const Text('Instructions are unavailable for this exercise.'),
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('${index + 1}. $step'),
            ),
        ],
      ),
    );
  }
}
