import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../history/progress_repository.dart';
import '../../domain/home_models.dart';
import 'dashboard_components.dart';

/// Conditional smart banners (pending joint-workout invitations and offline sync queue).
class HomeSmartBanners extends StatelessWidget {
  const HomeSmartBanners({
    required this.pendingInvitations,
    required this.pendingSyncCount,
    required this.syncing,
    required this.respondingInvitationId,
    required this.onSyncNow,
    required this.onRespondInvitation,
    super.key,
  });

  final List<HomePendingInvitation> pendingInvitations;
  final int pendingSyncCount;
  final bool syncing;
  final String? respondingInvitationId;
  final VoidCallback onSyncNow;
  final void Function(String invitationId, String decision) onRespondInvitation;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      children: [
        if (pendingSyncCount > 0) ...[
          DashboardCard(
            key: const Key('home-offline-sync-banner'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: colors.amber.withValues(alpha: .10),
            borderColor: colors.amber.withValues(alpha: .32),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  color: colors.amber,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$pendingSyncCount ${pendingSyncCount == 1 ? 'workout' : 'workouts'} waiting to sync',
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: colors.text,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('home-sync-now'),
                  onPressed: syncing ? null : onSyncNow,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.amber,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 32),
                  ),
                  child: syncing
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.amber,
                          ),
                        )
                      : Text(
                          'SYNC NOW',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.amber,
                            letterSpacing: .8,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (final invite in pendingInvitations) ...[
          DashboardCard(
            key: Key('home-joint-invite-${invite.invitationId}'),
            padding: const EdgeInsets.all(14),
            color: colors.accent.withValues(alpha: .08),
            borderColor: colors.accent.withValues(alpha: .28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.group_rounded, color: colors.accent, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'JOINT WORKOUT INVITE',
                        style: GymTypography.display(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: colors.accent,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    Text(
                      _formatDateTime(invite.startAtUtc.toLocal()),
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  invite.programName == null
                      ? '${invite.ownerDisplayName} invited you to train together.'
                      : '${invite.ownerDisplayName} invited you to ${invite.programName}.',
                  style: GymTypography.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: Key('home-invite-accept-${invite.invitationId}'),
                        onPressed: respondingInvitationId == invite.invitationId
                            ? null
                            : () => onRespondInvitation(
                                invite.invitationId,
                                'accepted',
                              ),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: colors.onAccent,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'ACCEPT',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.onAccent,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: Key('home-invite-decline-${invite.invitationId}'),
                        onPressed: respondingInvitationId == invite.invitationId
                            ? null
                            : () => onRespondInvitation(
                                invite.invitationId,
                                'declined',
                              ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.text,
                          side: BorderSide(color: colors.hairline),
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'DECLINE',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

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

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final current = session;

    if (current != null && current.isCompleted) {
      return DashboardCard(
        key: const Key('today-workout-card'),
        color: colors.green.withValues(alpha: .08),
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
                  ? '${current.completedSets} sets logged · ${_formatCompactNumber(current.completedVolumeKg)} kg volume'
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
                minimumSize: const Size(double.infinity, 40),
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
      return DashboardCard(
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
                      Text(
                        exercise.targetLoadKg != null
                            ? '${exercise.targetSets}×${exercise.targetReps} · ${_formatWeight(exercise.targetLoadKg!)}'
                            : '${exercise.targetSets}×${exercise.targetReps}',
                        style: GymTypography.body(
                          fontSize: 11,
                          color: colors.muted,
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
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('home-start-workout'),
                    onPressed: () => current.isScheduled
                        ? onStartScheduled(current)
                        : onStartProgram(current),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: colors.onAccent,
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      'START WORKOUT',
                      style: GymTypography.display(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.onAccent,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
                if (current.isRecentProgram) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('home-schedule-session'),
                    onPressed: onOpenPlan,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.text,
                      side: BorderSide(color: colors.hairline),
                      minimumSize: const Size(0, 44),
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
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return DashboardCard(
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
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('home-start-workout'),
                  onPressed: onOpenWorkouts,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    minimumSize: const Size(0, 42),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    'START WORKOUT',
                    style: GymTypography.display(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.onAccent,
                      letterSpacing: .8,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('home-schedule-session'),
                onPressed: onOpenPlan,
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.text,
                  side: BorderSide(color: colors.hairline),
                  minimumSize: const Size(0, 42),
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Two side-by-side half-width Bento cards inspired by the reference layout:
/// Left: 8-week Volume trend with smooth area curve.
/// Right: This week's Workouts, Total Sets, and Reps with vs.-last-week deltas.
class WeeklyBentoRow extends StatelessWidget {
  const WeeklyBentoRow({
    required this.summary,
    required this.unavailable,
    required this.onOpenProgress,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final VoidCallback onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final useBodyweight =
        data != null &&
        data.volumeKg <= 0 &&
        data.weeklyVolumeTrend.every((v) => v <= 0) &&
        (data.bodyweightReps > 0 ||
            data.previousBodyweightReps > 0 ||
            data.weeklyBodyweightTrend.any((v) => v > 0));
    final trendValues = data == null
        ? const <double>[]
        : useBodyweight
        ? data.weeklyBodyweightTrend.map((v) => v.toDouble()).toList()
        : data.weeklyVolumeTrend;

    final volumeValue = data == null
        ? '—'
        : useBodyweight
        ? '${data.bodyweightReps}'
        : _formatCompactNumber(data.volumeKg);
    final volumeUnit = data == null
        ? ''
        : useBodyweight
        ? 'bw reps'
        : 'kg';
    final volumeDelta = data == null
        ? null
        : useBodyweight
        ? _percentDelta(
            data.bodyweightReps.toDouble(),
            data.previousBodyweightReps.toDouble(),
          )
        : _percentDelta(data.volumeKg, data.previousVolumeKg);

    final sessionsDelta = data == null
        ? null
        : _signedIntDelta(data.sessions - data.previousSessions);
    final setsDelta = data == null
        ? null
        : _signedIntDelta(data.totalSets - data.previousTotalSets);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DashboardCard(
              key: const Key('home-volume-card'),
              onTap: onOpenProgress,
              semanticLabel: 'View volume trend in progress',
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.fitness_center_rounded,
                        size: 14,
                        color: colors.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          useBodyweight ? 'Bodyweight' : 'Volume',
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '8-week trend',
                    style: GymTypography.body(
                      fontSize: 10,
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                volumeValue,
                                style: GymTypography.display(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: colors.text,
                                  height: 1,
                                ),
                              ),
                              if (volumeUnit.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Text(
                                  volumeUnit,
                                  style: GymTypography.body(
                                    fontSize: 11,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (volumeDelta != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          volumeDelta.text,
                          style: GymTypography.body(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: volumeDelta.positive
                                ? colors.green
                                : colors.accent,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 54,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _VolumeTrendPainter(
                        values: trendValues,
                        lineColor: colors.accent,
                        fillTop: colors.accent.withValues(alpha: .28),
                        fillBottom: colors.accent.withValues(alpha: .02),
                        baselineColor: colors.hairline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DashboardCard(
              key: const Key('home-kpi-card'),
              onTap: onOpenProgress,
              semanticLabel: 'View weekly workout summary in progress',
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bolt_rounded, size: 14, color: colors.accent),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'This week',
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Training output',
                    style: GymTypography.body(
                      fontSize: 10,
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        data == null ? '—' : '${data.sessions}',
                        style: GymTypography.display(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          data?.sessions == 1 ? 'workout' : 'workouts',
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.muted,
                          ),
                        ),
                      ),
                      if (sessionsDelta != null)
                        Text(
                          sessionsDelta.text,
                          style: GymTypography.body(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: sessionsDelta.positive
                                ? colors.green
                                : colors.muted,
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: 10),
                  _CompactKpiRow(
                    label: 'Sets',
                    value: data == null ? '—' : '${data.totalSets}',
                    delta: setsDelta,
                  ),
                  const SizedBox(height: 6),
                  _CompactKpiRow(
                    label: 'Reps',
                    value: data == null ? '—' : '${data.totalReps}',
                    delta: data == null
                        ? null
                        : _percentDelta(
                            data.totalReps.toDouble(),
                            data.previousTotalReps.toDouble(),
                          ),
                  ),
                  if (data == null && unavailable) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Unavailable',
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactKpiRow extends StatelessWidget {
  const _CompactKpiRow({required this.label, required this.value, this.delta});

  final String label;
  final String value;
  final _Delta? delta;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        Text(
          label,
          style: GymTypography.body(fontSize: 11, color: colors.muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: GymTypography.display(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                if (delta != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    delta!.text,
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: delta!.positive ? colors.green : colors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-width card preserving the exact visual WeekActivityChart widget
/// fed with real Mon-Sun daily workout sets/activity.
class ThisWeekActivityCard extends StatelessWidget {
  const ThisWeekActivityCard({
    required this.summary,
    required this.unavailable,
    required this.now,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final DateTime now;

  List<WeekActivity> _buildBars() {
    const fallbackLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final daily = summary?.dailyActivity;
    if (daily == null || daily.length != 7) {
      return [
        for (final label in fallbackLabels)
          WeekActivity(label: label, percent: 0),
      ];
    }
    final maxSets = daily.fold<int>(0, (best, d) => math.max(best, d.sets));
    return [
      for (final day in daily)
        WeekActivity(
          label: day.label,
          percent: maxSets == 0 || day.sets <= 0
              ? 0
              : (day.sets / maxSets * 100).clamp(12.0, 100.0),
        ),
    ];
  }

  int _highlightIndex() {
    final daily = summary?.dailyActivity;
    if (daily != null && daily.length == 7) {
      final index = daily.indexWhere((d) => d.isToday);
      if (index >= 0) return index;
    }
    return now.toLocal().weekday - 1;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final trailingText = data == null
        ? (unavailable ? 'Unavailable' : 'Loading…')
        : '${data.totalSets} sets · ${data.totalReps} reps';

    return DashboardCard(
      key: const Key('home-week-activity-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardSectionLabel(
            label: 'This Week',
            trailing: Text(
              trailingText,
              style: GymTypography.body(fontSize: 10, color: colors.muted),
            ),
          ),
          const SizedBox(height: 12),
          WeekActivityChart(
            activity: _buildBars(),
            highlightIndex: _highlightIndex(),
          ),
        ],
      ),
    );
  }
}

/// Full-width Last 30 days pill-grid + real streak & weekly consistency card,
/// inspired by the top full-width card in the visual reference.
class ConsistencyCard extends StatelessWidget {
  const ConsistencyCard({
    required this.consistency,
    required this.unavailable,
    required this.onOpenProgress,
    super.key,
  });

  final HomeConsistency? consistency;
  final bool unavailable;
  final VoidCallback onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = consistency;
    final days = data != null && data.last30Days.length == 30
        ? data.last30Days
        : List<bool>.filled(30, false);

    return DashboardCard(
      key: const Key('home-consistency-card'),
      onTap: onOpenProgress,
      semanticLabel: 'View 30-day workout consistency in progress',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'LAST 30 DAYS',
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
              Icon(Icons.chevron_right_rounded, size: 16, color: colors.muted),
            ],
          ),
          const SizedBox(height: 12),
          for (var row = 0; row < 3; row++) ...[
            if (row > 0) const SizedBox(height: 7),
            Row(
              children: [
                for (var col = 0; col < 10; col++) ...[
                  if (col > 0) const SizedBox(width: 5),
                  Expanded(
                    child: _DayPill(
                      active: days[row * 10 + col],
                      isToday: row * 10 + col == 29,
                    ),
                  ),
                ],
              ],
            ),
          ],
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
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({required this.active, required this.isToday});

  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      height: 15,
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
    );
  }
}

class _VolumeTrendPainter extends CustomPainter {
  const _VolumeTrendPainter({
    required this.values,
    required this.lineColor,
    required this.fillTop,
    required this.fillBottom,
    required this.baselineColor,
  });

  final List<double> values;
  final Color lineColor;
  final Color fillTop;
  final Color fillBottom;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || values.every((v) => v <= 0)) {
      canvas.drawLine(
        Offset(0, size.height - 6),
        Offset(size.width, size.height - 6),
        Paint()
          ..color = baselineColor
          ..strokeWidth = 1.5,
      );
      return;
    }

    final maxVal = values.reduce(math.max);
    final minVal = values.reduce(math.min);
    final span = math.max(maxVal - minVal, maxVal * 0.25);
    final count = values.length;
    final points = List<Offset>.generate(count, (i) {
      final x = count == 1 ? size.width : size.width * i / (count - 1);
      final normalized = ((values[i] - minVal) / (span == 0 ? 1 : span)).clamp(
        0.0,
        1.0,
      );
      final y = size.height - 6 - normalized * (size.height - 14);
      return Offset(x, y);
    });

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      line.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillTop, fillBottom],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _VolumeTrendPainter old) =>
      old.values != values ||
      old.lineColor != lineColor ||
      old.fillTop != fillTop ||
      old.baselineColor != baselineColor;
}

/// Builds a concise 1-line training nudge from weekly muscle-group set counts.
String muscleFocusNudge(BodyMapData data) {
  if (!data.hasWorkoutHistory) {
    return 'Log your first workout to light up your weekly muscle map.';
  }
  final untouched = data.groups
      .where((g) => g.sets == 0)
      .map((g) => g.label)
      .toList();
  if (untouched.isEmpty) {
    return 'All 6 muscle groups trained this week — balanced work.';
  }
  if (untouched.length == data.groups.length) {
    return 'No sets logged yet this week — pick a session to get started.';
  }
  if (untouched.length == 1) {
    return '${untouched.first} is still at 0 sets this week.';
  }
  if (untouched.length == 2) {
    return '${untouched[0]} and ${untouched[1]} are still at 0 sets this week.';
  }
  return '${untouched[0]}, ${untouched[1]}, and ${untouched.length - 2} more are at 0 sets this week.';
}

class _Delta {
  const _Delta(this.text, {required this.positive});
  final String text;
  final bool positive;
}

_Delta? _percentDelta(double current, double previous) {
  if (previous <= 0) {
    if (current <= 0) return null;
    return const _Delta('New', positive: true);
  }
  final pct = ((current - previous) / previous * 100).round();
  if (pct == 0) return const _Delta('0%', positive: true);
  return _Delta('${pct > 0 ? '+' : ''}$pct%', positive: pct > 0);
}

_Delta? _signedIntDelta(int diff) {
  if (diff == 0) return null;
  return _Delta('${diff > 0 ? '+' : ''}$diff', positive: diff > 0);
}

String _formatCompactNumber(double value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}

String _formatWeight(double kg) =>
    kg == kg.roundToDouble() ? '${kg.round()}kg' : '${kg.toStringAsFixed(1)}kg';

String _formatLocalTime(String isoLocal) {
  final parsed = DateTime.tryParse(isoLocal);
  if (parsed == null) return 'TODAY';
  final h = parsed.hour.toString().padLeft(2, '0');
  final m = parsed.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String _formatDateTime(DateTime local) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final h = local.hour.toString().padLeft(2, '0');
  final m = local.minute.toString().padLeft(2, '0');
  return '${months[local.month - 1]} ${local.day} · $h:$m';
}
