import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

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
        child: Row(
          children: [
            SvgPicture.asset(
              'assets/images/growth.svg',
              width: 64,
              height: 64,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    quote?.trim().isNotEmpty == true
                        ? quote!
                        : 'Small progress, repeated daily, '
                              'becomes extraordinary strength.',
                    style: GymTypography.body(
                      fontSize: 15,
                      color: colors.red,
                      height: 1.1,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
