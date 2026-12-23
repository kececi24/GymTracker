import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';

class ExerciseCatalogueTile extends StatelessWidget {
  const ExerciseCatalogueTile({
    required this.exercise,
    required this.onTap,
    this.onDetails,
    this.selected = false,
    super.key,
  });

  final Map<String, dynamic> exercise;
  final VoidCallback onTap;
  final VoidCallback? onDetails;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final selectedFill = GymModeSwitch.selectedFill(context);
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

    final titleColor = selected ? Colors.white : colors.text;
    final subtitleColor = selected
        ? Colors.white.withValues(alpha: .88)
        : colors.muted;
    final iconColor = selected ? Colors.white : colors.muted;

    final infoWidget = onDetails == null
        ? Icon(Icons.info_outline, color: iconColor)
        : IconButton(
            tooltip: 'Exercise details',
            onPressed: onDetails,
            icon: Icon(Icons.info_outline, color: iconColor),
          );

    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? selectedFill : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? Colors.transparent : colors.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          title: Text(exercise['name'] as String? ?? 'Exercise'),
          titleTextStyle: GymTypography.display(
            fontSize: 14,
            color: titleColor,
          ),
          subtitle: subtitle.isEmpty ? null : Text(subtitle),
          subtitleTextStyle: GymTypography.body(
            fontSize: 12,
            color: subtitleColor,
          ),
          trailing: selected
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    infoWidget,
                  ],
                )
              : infoWidget,
          onTap: onTap,
        ),
      ),
    );
  }
}
