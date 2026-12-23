import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../../core/widgets/detail_scaffold.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import '../widgets/consistency_card.dart';

/// Enlarged "Day N of 30" / "Last 30 Days" consistency detail screen.
class Last30DaysDetailScreen extends StatelessWidget {
  const Last30DaysDetailScreen({
    required this.consistency,
    required this.unavailable,
    this.accountCreatedAtUtc,
    this.now,
    this.asSheet = false,
    super.key,
  });

  final HomeConsistency? consistency;
  final bool unavailable;
  final DateTime? accountCreatedAtUtc;
  final DateTime? now;
  final bool asSheet;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = consistency;
    final window = resolveConsistencyWindow(
      data,
      accountCreatedAtUtc: accountCreatedAtUtc,
      now: now,
    );

    final content = DashboardCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  window.headerLabel,
                  key: const Key('consistency-detail-header-label'),
                  style: GymTypography.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              Text(
                data == null
                    ? (unavailable ? 'Unavailable' : 'Loading…')
                    : '${window.activeDays}/${window.days.length} active · ${data.sessionsThisWeek}/wk',
                style: GymTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            window.isColdStart
                ? 'Day ${window.daysSinceStart} of your first 30 days — building from Day 1.'
                : 'Rolling 30-day workout consistency.',
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
          const SizedBox(height: 18),
          ConsistencyPillGrid(
            window: window,
            pillHeight: 34,
            rowSpacing: 10,
            colSpacing: 6,
            showDayLabels: true,
            now: now,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _LegendDot(color: colors.accent, label: 'Trained'),
              _LegendDot(
                color: colors.fill,
                borderColor: colors.hairline,
                label: 'Rest',
              ),
              _LegendDot(
                color: colors.fill,
                borderColor: colors.electric,
                label: 'Today',
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: colors.hairline),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: colors.accent,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data == null
                          ? '—'
                          : '${data.currentStreakDays} day streak',
                      style: GymTypography.display(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      data == null
                          ? 'Workout streak & weekly consistency'
                          : 'This week: ${data.sessionsThisWeek} · Last week: ${data.sessionsLastWeek}',
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (data != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'BEST: ${data.bestStreakDays}',
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                      letterSpacing: .6,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Counts active workout days · resets after 5 consecutive rest days.',
            style: GymTypography.body(fontSize: 11, color: colors.muted),
          ),
        ],
      ),
    );
    if (asSheet) {
      return HomeWidgetDetailSheetScaffold(
        screenKey: const Key('consistency-detail-screen'),
        backKey: const Key('consistency-detail-back'),
        scrollKey: const Key('consistency-detail-scroll'),
        headerLabel: window.headerLabel,
        child: content,
      );
    }
    return HomeWidgetDetailScaffold(
      screenKey: const Key('consistency-detail-screen'),
      backKey: const Key('consistency-detail-back'),
      headerLabel: window.headerLabel,
      child: content,
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: borderColor == null
                ? null
                : Border.all(color: borderColor!, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GymTypography.body(fontSize: 11, color: colors.muted),
        ),
      ],
    );
  }
}
