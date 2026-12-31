import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/formatters/compact_volume.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../../progress/domain/home_summary_models.dart';

/// Primary CTA card showing today's scheduled session, completion summary,
/// recent program fallback, or quick-start actions for new/unplanned accounts.
class TodayWorkoutCard extends StatelessWidget {
  const TodayWorkoutCard({
    required this.session,
    required this.hasWorkoutHistory,
    required this.unavailable,
    required this.onStartScheduled,
    required this.onStartProgram,
    required this.onOpenWorkouts,
    required this.onOpenPlan,
    required this.onOpenProgress,
    this.imperial = false,
    super.key,
  });

  final HomeTodaySession? session;
  final bool hasWorkoutHistory;
  final bool unavailable;
  final ValueChanged<HomeTodaySession> onStartScheduled;
  final ValueChanged<HomeTodaySession> onStartProgram;
  final VoidCallback onOpenWorkouts;
  final VoidCallback onOpenPlan;
  final VoidCallback onOpenProgress;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final current = session;

    if (current != null && current.isCompleted) {
      return GymViaCard(
        highlighted: true,
        radius: 24,
        key: const Key('today-workout-card'),
        backgroundColor: colors.green.withValues(alpha: .08),
        borderColor: colors.green.withValues(alpha: .28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: colors.green, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "TODAY'S WORKOUT COMPLETE",
                    style: GymTypography.display(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.green,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              current.programName,
              style: GymTypography.display(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              current.completedVolumeKg > 0
                  ? '${current.completedSets} sets logged · ${formatCompactVolume(weightForDisplay(current.completedVolumeKg, imperial: imperial))} ${volumeUnit(imperial: imperial)}'
                  : '${current.completedSets} sets logged today',
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('home-review-completed'),
              onPressed: onOpenProgress,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.green,
                side: BorderSide(color: colors.green.withValues(alpha: .4)),
                minimumSize: const Size(double.infinity, 48),
              ),
              icon: const Icon(Icons.bar_chart_rounded, size: 16),
              label: Text(
                'REVIEW IN PROGRESS',
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.green,
                  letterSpacing: .9,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (current != null) {
      final preview = current.exercises.take(4).toList();
      final remaining = current.exercises.length - preview.length;
      final timeLabel = current.localStart == null
          ? null
          : _formatLocalTime(current.localStart!);
      return GymViaCard(
        highlighted: true,
        radius: 24,
        key: const Key('today-workout-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardSectionLabel(
              label: current.isScheduled ? "Today's Workout" : 'Next Workout',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  timeLabel ?? 'ACTIVE PROGRAM',
                  style: GymTypography.display(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: colors.accent,
                    letterSpacing: .8,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              current.programName,
              style: GymTypography.display(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            if (current.exercises.isNotEmpty)
              Text(
                '${current.exercises.fold<int>(0, (count, move) => count + move.targetSets)} planned sets',
                key: const Key('home-today-set-count'),
                style: TextStyle(
                  color: colors.accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final exercise in preview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          exercise.exerciseName,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          exercise.targetLoadKg != null
                              ? '${exercise.targetSets}×${exercise.targetReps} · ${formatWeightLoad(exercise.targetLoadKg!, imperial: imperial)}'
                              : '${exercise.targetSets}×${exercise.targetReps}',
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (remaining > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '+$remaining more ${remaining == 1 ? 'exercise' : 'exercises'}',
                    style: GymTypography.body(
                      fontSize: 11,
                      color: colors.muted,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final stackCurrentActions =
                    current.isRecentProgram &&
                    MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                final startButton = FilledButton.icon(
                  key: const Key('home-start-workout'),
                  onPressed: () => current.isScheduled
                      ? onStartScheduled(current)
                      : onStartProgram(current),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    'START WORKOUT',
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onPrimary,
                      letterSpacing: 1,
                    ),
                  ),
                );
                final planButton = OutlinedButton(
                  key: const Key('home-schedule-session'),
                  onPressed: onOpenPlan,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.text,
                    side: BorderSide(color: colors.hairline),
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(
                    'PLAN',
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                      letterSpacing: .8,
                    ),
                  ),
                );
                if (stackCurrentActions) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      startButton,
                      const SizedBox(height: 8),
                      planButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: startButton),
                    if (current.isRecentProgram) ...[
                      const SizedBox(width: 8),
                      planButton,
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      );
    }

    final stackFallbackActions =
        MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final startFallbackButton = FilledButton.icon(
      key: const Key('home-start-workout'),
      onPressed: onOpenWorkouts,
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        minimumSize: const Size(0, 48),
      ),
      icon: const Icon(Icons.play_arrow_rounded, size: 18),
      label: Text(
        'START WORKOUT',
        style: GymTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onPrimary,
          letterSpacing: .8,
        ),
      ),
    );
    final scheduleFallbackButton = OutlinedButton.icon(
      key: const Key('home-schedule-session'),
      onPressed: onOpenPlan,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.text,
        side: BorderSide(color: colors.hairline),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      icon: const Icon(Icons.calendar_today_rounded, size: 14),
      label: Text(
        'SCHEDULE',
        style: GymTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: colors.text,
          letterSpacing: .8,
        ),
      ),
    );

    return GymViaCard(
      highlighted: true,
      key: const Key('today-workout-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DashboardSectionLabel(label: "Today's Workout"),
          const SizedBox(height: 8),
          Text(
            hasWorkoutHistory
                ? 'No session scheduled today'
                : 'Start your first workout',
            style: GymTypography.display(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            unavailable
                ? 'Jump into a quick session or schedule a workout on your plan.'
                : hasWorkoutHistory
                ? 'Start a quick session now or schedule a program for today.'
                : 'Log your first sets to unlock weekly volume trends and your muscle map.',
            style: GymTypography.body(
              fontSize: 12,
              color: colors.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          if (stackFallbackActions)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                startFallbackButton,
                const SizedBox(height: 8),
                scheduleFallbackButton,
              ],
            )
          else
            Row(
              children: [
                Expanded(child: startFallbackButton),
                const SizedBox(width: 8),
                scheduleFallbackButton,
              ],
            ),
        ],
      ),
    );
  }
}

String _formatLocalTime(String isoLocal) {
  final parsed = DateTime.tryParse(isoLocal);
  if (parsed == null) return 'TODAY';
  final h = parsed.hour.toString().padLeft(2, '0');
  final m = parsed.minute.toString().padLeft(2, '0');
  return '$h:$m';
}
