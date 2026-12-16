import 'package:flutter/material.dart';

import 'workout_screen.dart';

class WorkoutsPage extends StatelessWidget {
  const WorkoutsPage({this.workoutKey, this.isActive = true, super.key});

  final GlobalKey<WorkoutScreenState>? workoutKey;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return WorkoutScreen(key: workoutKey, isActiveTab: isActive);
  }
}
