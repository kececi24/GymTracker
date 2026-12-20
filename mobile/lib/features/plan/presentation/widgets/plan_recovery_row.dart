import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanRecoveryRow extends StatelessWidget {
  const PlanRecoveryRow({super.key});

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
            decoration: planCard(
              context,
              radius: 12,
              color: colors.accent.withValues(alpha: .1),
              border: colors.accent.withValues(alpha: .24),
            ),
            child: Icon(Icons.fitness_center, size: 19, color: colors.accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recovery Day', style: planDisplay(context, 13)),
                const SizedBox(height: 5),
                Text('Mobility · Walking · Rest', style: planBody(context, 9)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
