import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanScheduleButton extends StatelessWidget {
  const PlanScheduleButton({required this.onSchedule, super.key});
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onSchedule,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'SCHEDULE WORKOUT',
                  style: planDisplay(
                    context,
                    10,
                    color: Colors.white,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
