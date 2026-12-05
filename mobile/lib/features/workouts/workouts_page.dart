import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import 'workout_screen.dart';

class WorkoutsPage extends StatelessWidget {
  const WorkoutsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildGymTheme(Brightness.dark),
      child: const WorkoutScreen(),
    );
  }
}
