import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanExerciseRow extends StatelessWidget {
  const PlanExerciseRow({
    required this.index,
    required this.name,
    required this.sets,
    required this.reps,
    required this.complete,
    super.key,
  });

  final int index;
  final String name;
  final int sets;
  final int reps;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      constraints: const BoxConstraints(minHeight: 71),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: planCard(context),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: planCard(
              context,
              radius: 12,
              color: colors.accent.withValues(alpha: .1),
              border: colors.accent.withValues(alpha: .24),
            ),
            child: Text(
              '${index + 1}',
              style: planDisplay(
                context,
                13,
                color: colors.accent,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: planDisplay(context, 13),
                ),
                const SizedBox(height: 5),
                Text('$sets sets · $reps reps', style: planBody(context, 9)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: complete
                  ? colors.accent.withValues(alpha: .1)
                  : colors.fill,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (complete) ...[
                  Icon(Icons.check, size: 12, color: colors.accent),
                  const SizedBox(width: 3),
                ],
                Text(
                  complete ? 'Completed' : 'Planned',
                  style: planBody(
                    context,
                    8,
                    color: complete ? colors.accent : colors.muted,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_forward, size: 15, color: colors.accent),
        ],
      ),
    );
  }
}
