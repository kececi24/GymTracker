import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../domain/plan_models.dart';
import 'plan_styles.dart';

class PlanWorkoutHistoryCard extends StatelessWidget {
  const PlanWorkoutHistoryCard({
    required this.workout,
    required this.name,
    super.key,
  });

  final PlanWorkout workout;
  final String name;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(workout.localPerformedAt)
        .format(context);
    return Container(
      key: ValueKey('plan-history-${workout.id}'),
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: planCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: planDisplay(context, 13)),
          const SizedBox(height: 5),
          Text('$time · Completed', style: planBody(context, 9)),
        ],
      ),
    );
  }
}

class PlanSessionCard extends StatelessWidget {
  const PlanSessionCard({
    required this.session,
    required this.name,
    required this.onMove,
    required this.onCancel,
    required this.onStart,
    this.monthly = false,
    super.key,
  });

  final ScheduledSession session;
  final String name;
  final ValueChanged<ScheduledSession> onMove;
  final ValueChanged<ScheduledSession> onCancel;
  final ValueChanged<ScheduledSession> onStart;
  final bool monthly;

  @override
  Widget build(BuildContext context) =>
      monthly ? _buildMonthly(context) : _buildOverview(context);

  Widget _buildMonthly(BuildContext context) {
    final colors = context.gym;
    final cancelled = session.isCancelled;
    final completed = session.isCompleted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: planCard(
          context,
          color: completed
              ? Color.alphaBlend(
                  colors.accent.withValues(alpha: .08),
                  colors.card,
                )
              : colors.card,
          border: completed
              ? colors.accent.withValues(alpha: .28)
              : colors.hairline,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.fitness_center,
                    size: 19,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: planDisplay(context, 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cancelled
                            ? 'Cancelled'
                            : completed
                            ? 'Completed'
                            : 'Planned workout',
                        style: planBody(context, 9),
                      ),
                    ],
                  ),
                ),
                Text(
                  TimeOfDay.fromDateTime(session.localStart).format(context),
                  style: planDisplay(context, 13, color: colors.accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(height: 1, color: colors.track),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    completed
                        ? '✓ Completed'
                        : cancelled
                        ? 'Cancelled'
                        : 'Scheduled',
                    style: planBody(context, 9, weight: FontWeight.w500),
                  ),
                ),
                if (!cancelled && !completed) ...[
                  PopupMenuButton<String>(
                    tooltip: 'Manage session',
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.more_horiz, color: colors.muted),
                    onSelected: (action) {
                      if (action == 'move') onMove(session);
                      if (action == 'cancel') onCancel(session);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'move', child: Text('Move')),
                      PopupMenuItem(
                        value: 'cancel',
                        child: Text('Cancel session'),
                      ),
                    ],
                  ),
                  const SizedBox(width: 7),
                  InkWell(
                    onTap: () => onStart(session),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Open workout',
                        style: planBody(
                          context,
                          9,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverview(BuildContext context) {
    final colors = context.gym;
    final cancelled = session.isCancelled;
    final complete = session.isCompleted;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: planCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: planDisplay(context, 13)),
          const SizedBox(height: 5),
          Text(
            '${TimeOfDay.fromDateTime(session.localStart).format(context)} · ${complete
                ? 'Completed'
                : cancelled
                ? 'Cancelled'
                : 'Scheduled'}',
            style: planBody(context, 9),
          ),
          if (!cancelled && !complete)
            Row(
              children: [
                TextButton(
                  onPressed: () => onStart(session),
                  child: Text(
                    'START',
                    style: planDisplay(context, 10, color: colors.accent),
                  ),
                ),
                TextButton(
                  onPressed: () => onMove(session),
                  child: const Text('MOVE'),
                ),
                TextButton(
                  onPressed: () => onCancel(session),
                  child: const Text('CANCEL'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
