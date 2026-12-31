import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../progress/domain/progress_models.dart';

class AchievementBadgesCard extends StatelessWidget {
  const AchievementBadgesCard({
    required this.badges,
    this.unavailable = false,
    super.key,
  });

  final List<AchievementBadge> badges;
  final bool unavailable;

  static IconData _iconFor(String id) => switch (id) {
    'first-workout' => Icons.bolt_rounded,
    'three-day-streak' => Icons.local_fire_department_rounded,
    'ten-set-session' => Icons.fitness_center_rounded,
    _ => Icons.emoji_events_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final earnedCount = badges.where((badge) => badge.earned).length;
    final stackHeader = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final summaryText = Text(
      '$earnedCount/${badges.length} EARNED',
      key: const Key('achievement-badges-summary'),
      style: GymTypography.display(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: earnedCount > 0 ? colors.accent : colors.muted,
        letterSpacing: 1.0,
      ),
    );

    return GymViaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (unavailable)
            const DashboardSectionLabel(label: 'ACHIEVEMENTS')
          else if (stackHeader) ...[
            const DashboardSectionLabel(label: 'ACHIEVEMENTS'),
            const SizedBox(height: 4),
            summaryText,
          ] else
            DashboardSectionLabel(label: 'ACHIEVEMENTS', trailing: summaryText),
          const SizedBox(height: 12),
          if (!unavailable && badges.isNotEmpty) ...[
            LinearProgressIndicator(
              key: const Key('home-badge-progress'),
              value: earnedCount / badges.length,
              color: colors.accent,
              backgroundColor: colors.accentSoft,
              borderRadius: BorderRadius.circular(8),
              semanticsLabel: 'Badges earned: $earnedCount of ${badges.length}',
            ),
            const SizedBox(height: 12),
          ],
          if (unavailable)
            Text(
              'Achievement badges are unavailable right now.',
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            )
          else
            Column(
              children: [
                for (final (index, badge) in badges.indexed) ...[
                  if (index > 0) const SizedBox(height: 10),
                  _AchievementBadgeRow(badge: badge, icon: _iconFor(badge.id)),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _AchievementBadgeRow extends StatelessWidget {
  const _AchievementBadgeRow({required this.badge, required this.icon});

  final AchievementBadge badge;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final earned = badge.earned;
    final clampedCurrent = badge.currentValue.clamp(0, badge.targetValue);
    final statusLabel = earned
        ? 'EARNED'
        : '$clampedCurrent/${badge.targetValue}';
    final stackStatus = MediaQuery.textScalerOf(context).scale(1) >= 1.45;

    final statusPill = Container(
      key: Key('achievement-badge-status-${badge.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: earned ? colors.accent : colors.hairline),
      ),
      child: Text(
        statusLabel,
        style: GymTypography.display(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
          color: earned ? colors.accent : colors.muted,
        ),
      ),
    );

    final semanticLabel = earned
        ? '${badge.title}, earned. ${badge.description}'
        : '${badge.title}, in progress, $clampedCurrent of ${badge.targetValue}. ${badge.description}';

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        key: Key('achievement-badge-${badge.id}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: earned ? colors.accent.withValues(alpha: .09) : colors.fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: earned
                ? colors.accent.withValues(alpha: .3)
                : colors.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: earned
                          ? colors.accent.withValues(alpha: .16)
                          : colors.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: earned
                            ? colors.accent.withValues(alpha: .32)
                            : colors.hairline,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: earned ? colors.accent : colors.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge.title,
                        style: GymTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: earned ? colors.text : colors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        badge.description,
                        style: GymTypography.body(
                          fontSize: 11,
                          color: colors.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!stackStatus) ...[const SizedBox(width: 8), statusPill],
              ],
            ),
            if (stackStatus) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: statusPill,
              ),
            ],
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: badge.progress,
                minHeight: 5,
                backgroundColor: colors.track,
                valueColor: AlwaysStoppedAnimation<Color>(
                  earned ? colors.accent : colors.muted.withValues(alpha: .55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
