import 'package:flutter/material.dart';

import 'screens/workout_screen.dart';

class WorkoutsPage extends StatelessWidget {
  const WorkoutsPage({
    this.workoutKey,
    this.isActive = true,
    this.accountDisplayName,
    super.key,
  });

  final GlobalKey<WorkoutScreenState>? workoutKey;
  final bool isActive;
  final String? Function()? accountDisplayName;

  @override
  Widget build(BuildContext context) {
    return WorkoutScreen(
      key: workoutKey,
      isActiveTab: isActive,
      accountDisplayName: accountDisplayName,
    );
  }
}
