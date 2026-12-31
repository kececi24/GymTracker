import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import 'home_widget_zoom_route.dart';
import 'week_activity_chart.dart';

/// Full-width card preserving the exact visual WeekActivityChart widget
/// fed with real Mon-Sun daily workout sets/activity.
class ThisWeekActivityCard extends StatelessWidget {
  const ThisWeekActivityCard({
    required this.summary,
    required this.unavailable,
    required this.now,
    this.onOpenWeekActivity,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime now;
  final ValueChanged<Rect?>? onOpenWeekActivity;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final trailingText = data == null
        ? (unavailable ? 'Unavailable' : 'Loading…')
        : '${data.totalSets} sets · ${data.totalReps} reps';

    return Builder(
      builder: (cardContext) => GymViaCard(
        key: const Key('home-week-activity-card'),
        onTap: onOpenWeekActivity == null
            ? null
            : () => onOpenWeekActivity!(captureWidgetRect(cardContext)),
        semanticLabel: 'Open detailed weekly sets',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardSectionLabel(
              label: 'This Week',
              trailing: Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Text(
                          trailingText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: GymTypography.body(
                            fontSize: 10,
                            color: colors.muted,
                          ),
                        ),
                      ),
                      if (onOpenWeekActivity != null) ...[
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: colors.muted,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            WeekActivityChart(
              activity: buildWeekActivityBars(summary),
              highlightIndex: resolveWeekHighlightIndex(summary, now),
            ),
          ],
        ),
      ),
    );
  }
}
