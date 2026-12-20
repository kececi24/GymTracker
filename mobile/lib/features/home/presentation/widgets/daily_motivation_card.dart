import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';

class DailyMotivationCard extends StatelessWidget {
  const DailyMotivationCard({this.quote, super.key});

  final String? quote;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DashboardCard(
      key: const Key('home-daily-motivation-card'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 76),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'DAILY MOTIVATION',
              style: GymTypography.display(
                fontSize: 11,
                color: colors.muted,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              quote?.trim().isNotEmpty == true ? quote! : 'Small progress, repeated daily, becomes extraordinary strength.',
              style: GymTypography.body(
                fontSize: 13,
                color: colors.text,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
