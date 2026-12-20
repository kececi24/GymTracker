import 'package:flutter/material.dart';

import 'plan_styles.dart';

class PlanMonthlyRecoveryCard extends StatelessWidget {
  const PlanMonthlyRecoveryCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: planCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('RECOVER & RECHARGE', style: planDisplay(context, 13)),
          const SizedBox(height: 4),
          Text(
            'No sessions planned. Take a walk, stretch, and come back stronger.',
            style: planBody(context, 9).copyWith(height: 1.3),
          ),
        ],
      ),
    );
  }
}
