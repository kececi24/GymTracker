import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../progress/domain/home_summary_models.dart';
import '../../domain/home_metrics.dart';
import 'home_widget_zoom_route.dart';

/// Shared 10-column pill grid used by [ConsistencyCard] and
/// `Last30DaysDetailScreen`. In cold start, only elapsed days (Day 1..Today)
/// are shown starting from top-left while keeping fixed 10-column widths.
class ConsistencyPillGrid extends StatelessWidget {
  const ConsistencyPillGrid({
    required this.window,
    this.pillHeight = 15,
    this.rowSpacing = 7,
    this.colSpacing = 5,
    this.showDayLabels = false,
    this.now,
    super.key,
  });

  final ConsistencyWindow window;
  final double pillHeight;
  final double rowSpacing;
  final double colSpacing;
  final bool showDayLabels;
  final DateTime? now;

  String _labelFor(int index) {
    if (window.isColdStart) {
      return '${index + 1}';
    }
    final localNow = (now ?? DateTime.now()).toLocal();
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final daysAgo = window.todayIndex - index;
    final date = DateTime(today.year, today.month, today.day - daysAgo);
    return '${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    final totalVisible = window.days.length;
    final rowCount = ((totalVisible - 1) ~/ 10) + 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < rowCount; row++) ...[
          if (row > 0) SizedBox(height: rowSpacing),
          Row(
            children: [
              for (var col = 0; col < 10; col++) ...[
                if (col > 0) SizedBox(width: colSpacing),
                Expanded(
                  child: (row * 10 + col) < totalVisible
                      ? _DayPill(
                          key: Key('consistency-day-pill-${row * 10 + col}'),
                          active: window.days[row * 10 + col],
                          isToday: row * 10 + col == window.todayIndex,
                          height: pillHeight,
                          label: showDayLabels
                              ? _labelFor(row * 10 + col)
                              : null,
                        )
                      : SizedBox(height: pillHeight),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Full-width Last 30 days (or cold-start Day N of 30) pill-grid + real streak
/// & weekly consistency card.
class ConsistencyCard extends StatelessWidget {
  const ConsistencyCard({
    required this.consistency,
    required this.unavailable,
    this.accountCreatedAtUtc,
    this.now,
    this.onOpenConsistency,
    this.onOpenProgress,
    super.key,
  });

  final HomeConsistency? consistency;
  final bool unavailable;
  final DateTime? accountCreatedAtUtc;
  final DateTime? now;
  final ValueChanged<Rect?>? onOpenConsistency;
  final VoidCallback? onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = consistency;
    final window = resolveConsistencyWindow(
      data,
      accountCreatedAtUtc: accountCreatedAtUtc,
      now: now,
    );

    return Builder(
      builder: (cardContext) => DashboardCard(
        key: const Key('home-consistency-card'),
        onTap: () {
          if (onOpenConsistency != null) {
            onOpenConsistency!(captureWidgetRect(cardContext));
          } else {
            onOpenProgress?.call();
          }
        },
        semanticLabel: window.isColdStart
            ? 'Open workout consistency details, day ${window.daysSinceStart} of 30'
            : 'Open 30-day workout consistency details',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    window.headerLabel,
                    key: const Key('consistency-header-label'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 11,
                      color: colors.muted,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      data == null
                          ? (unavailable ? 'Unavailable' : 'Loading…')
                          : '${data.sessionsLast30Days} · ${data.sessionsThisWeek}/wk',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        fontSize: 11,
                        color: colors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: colors.muted,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConsistencyPillGrid(window: window, now: now),
            const SizedBox(height: 14),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.accent,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data == null
                            ? '—'
                            : '${data.currentStreakDays} day streak',
                        style: GymTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        data == null
                            ? 'Workout streak & weekly consistency'
                            : 'This week: ${data.sessionsThisWeek} · Last week: ${data.sessionsLastWeek}',
                        style: GymTypography.body(
                          fontSize: 10,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (data != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'BEST: ${data.bestStreakDays}',
                      style: GymTypography.display(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colors.accent,
                        letterSpacing: .6,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.active,
    required this.isToday,
    this.height = 15,
    this.label,
    super.key,
  });

  final bool active;
  final bool isToday;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? colors.accent : colors.fill,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: isToday
              ? colors.electric
              : active
              ? colors.accent
              : colors.hairline,
          width: isToday ? 1.8 : 1,
        ),
      ),
      child: label == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label!,
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? Colors.white
                        : isToday
                        ? colors.text
                        : colors.muted,
                  ),
                ),
              ),
            ),
    );
  }
}
