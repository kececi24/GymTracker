import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class ExerciseCatalogueTile extends StatelessWidget {
  const ExerciseCatalogueTile({
    required this.exercise,
    required this.onTap,
    this.onDetails,
    super.key,
  });

  final Map<String, dynamic> exercise;
  final VoidCallback onTap;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final target = exercise['primaryTarget'] as Map?;
    final primary = (exercise['primaryMuscles'] as List?)
        ?.whereType<String>()
        .join(', ');
    final subtitle = [
      target?['label'] ??
          (primary != null && primary.isNotEmpty
              ? primary
              : exercise['primaryMuscleGroup']),
      exercise['defaultEquipment'],
      exercise['difficulty'],
    ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');

    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text(exercise['name'] as String? ?? 'Exercise'),
        titleTextStyle: GymTypography.display(fontSize: 14, color: colors.text),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        subtitleTextStyle: GymTypography.body(
          fontSize: 12,
          color: colors.muted,
        ),
        trailing: onDetails == null
            ? Icon(Icons.info_outline, color: colors.muted)
            : IconButton(
                tooltip: 'Exercise details',
                onPressed: onDetails,
                icon: const Icon(Icons.info_outline),
              ),
        onTap: onTap,
      ),
    );
  }
}
