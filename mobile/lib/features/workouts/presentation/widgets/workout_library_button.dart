import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../../../core/theme/gym_theme.dart';

class WorkoutLibraryButton extends StatelessWidget {
  const WorkoutLibraryButton({
    super.key,
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: context.gym.accent,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Text(
        text,
        style: GymTypography.display(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }
}
