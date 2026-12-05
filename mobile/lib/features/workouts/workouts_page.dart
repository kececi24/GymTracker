import 'package:flutter/material.dart';

import 'workout_screen.dart';

class WorkoutsPage extends StatelessWidget {
  const WorkoutsPage({this.workoutKey, super.key});

  final GlobalKey<WorkoutScreenState>? workoutKey;

  @override
  Widget build(BuildContext context) {
    return WorkoutScreen(key: workoutKey);
  }
}
