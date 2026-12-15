import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../history/progress_repository.dart';
import '../../domain/home_models.dart';
import 'dashboard_components.dart';
import 'home_widget_zoom_route.dart';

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
                    minimumSize: const Size(48, 48),
                  ),
                  child: syncing
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.amber,
                            semanticsLabel: 'Syncing workouts',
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
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          'ACCEPT',
                          style: GymTypography.display(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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
                          minimumSize: const Size(0, 48),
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
                  ? '${current.completedSets} sets logged · ${formatCompactVolume(current.completedVolumeKg)} kg volume'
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
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    'START WORKOUT',
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
      ),
      icon: const Icon(Icons.play_arrow_rounded, size: 18),
      label: Text(
        'START WORKOUT',
        style: GymTypography.display(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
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

enum VolumeMetricMode { resistance, bodyweight }

/// A single Monday-to-Sunday week point for the 8-week Volume trend chart.
@immutable
class ResolvedVolumeWeek {
  const ResolvedVolumeWeek({
    required this.startDate,
    required this.volumeKg,
    required this.bodyweightReps,
    this.sessions,
    this.sets,
  });

  final DateTime startDate;
  final double volumeKg;
  final int bodyweightReps;
  final int? sessions;
  final int? sets;

  double valueFor(VolumeMetricMode mode) => mode == VolumeMetricMode.bodyweight
      ? bodyweightReps.toDouble()
      : volumeKg;
}

const _shortMonths = [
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

/// Formats a Monday–Sunday week range such as `Nov 16–22` or `Nov 30–Dec 6`.
String formatWeekRange(DateTime monday) {
  final start = DateTime(monday.year, monday.month, monday.day);
  final end = DateTime(start.year, start.month, start.day + 6);
  final startMonth = _shortMonths[start.month - 1];
  final endMonth = _shortMonths[end.month - 1];
  if (start.month == end.month) {
    return '$startMonth ${start.day}–${end.day}';
  }
  return '$startMonth ${start.day}–$endMonth ${end.day}';
}

/// Formats a compact week start date for the X-axis such as `Nov 16`.
String formatShortWeekDate(DateTime monday) =>
    '${_shortMonths[monday.month - 1]} ${monday.day}';

/// Resolves the 8 Monday-based weekly points using backend `weeklyTrend` when
/// available, or computes exact Monday–Sunday ranges from [now] as a fallback.
List<ResolvedVolumeWeek> resolveWeeklyTrendPoints(
  HomeWeeklySummary? summary, {
  DateTime? now,
}) {
  if (summary == null) return const [];
  if (summary.weeklyTrend.isNotEmpty) {
    return [
      for (final point in summary.weeklyTrend)
        ResolvedVolumeWeek(
          startDate: DateTime(
            point.startDate.year,
            point.startDate.month,
            point.startDate.day,
          ),
          volumeKg: point.volumeKg,
          bodyweightReps: point.bodyweightReps,
          sessions: point.sessions,
          sets: point.sets,
        ),
    ];
  }
  final count = math.max(
    summary.weeklyVolumeTrend.length,
    summary.weeklyBodyweightTrend.length,
  );
  if (count == 0) return const [];
  final localNow = (now ?? DateTime.now()).toLocal();
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  final thisMonday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - 1),
  );
  final firstMonday = DateTime(
    thisMonday.year,
    thisMonday.month,
    thisMonday.day - 7 * (count - 1),
  );
  return List<ResolvedVolumeWeek>.generate(count, (i) {
    final start = DateTime(
      firstMonday.year,
      firstMonday.month,
      firstMonday.day + i * 7,
    );
    final vol = i < summary.weeklyVolumeTrend.length
        ? summary.weeklyVolumeTrend[i]
        : 0.0;
    final bw = i < summary.weeklyBodyweightTrend.length
        ? summary.weeklyBodyweightTrend[i]
        : 0;
    final isCurrent = i == count - 1;
    final isPrevious = i == count - 2;
    return ResolvedVolumeWeek(
      startDate: start,
      volumeKg: vol,
      bodyweightReps: bw,
      sessions: isCurrent
          ? summary.sessions
          : isPrevious
          ? summary.previousSessions
          : null,
      sets: isCurrent
          ? summary.totalSets
          : isPrevious
          ? summary.previousTotalSets
          : null,
    );
  });
}

/// Resolved Training Volume / Bodyweight presentation metrics shared between
/// the Home bento card and the enlarged Volume detail screen.
@immutable
class VolumeTrendMetrics {
  const VolumeTrendMetrics({
    required this.mode,
    required this.title,
    required this.valueText,
    required this.unit,
    required this.delta,
    required this.trendValues,
    required this.currentRaw,
    required this.previousRaw,
    required this.hasOnlyBodyweightActivity,
    required this.bodyweightRepsThisWeek,
  });

  final VolumeMetricMode mode;
  final String title;
  final String valueText;
  final String unit;
  final HomeMetricDelta? delta;
  final List<double> trendValues;
  final double currentRaw;
  final double previousRaw;
  final bool hasOnlyBodyweightActivity;
  final int bodyweightRepsThisWeek;

  bool get useBodyweight => mode == VolumeMetricMode.bodyweight;

  static VolumeTrendMetrics fromSummary(
    HomeWeeklySummary? data, {
    VolumeMetricMode mode = VolumeMetricMode.resistance,
  }) {
    final hasOnlyBodyweight =
        data != null &&
        data.volumeKg <= 0 &&
        data.weeklyVolumeTrend.every((v) => v <= 0) &&
        (data.bodyweightReps > 0 ||
            data.previousBodyweightReps > 0 ||
            data.weeklyBodyweightTrend.any((v) => v > 0));
    final useBodyweight = mode == VolumeMetricMode.bodyweight;
    final trendValues = data == null
        ? const <double>[]
        : useBodyweight
        ? data.weeklyBodyweightTrend.map((v) => v.toDouble()).toList()
        : data.weeklyVolumeTrend;
    final valueText = data == null
        ? '—'
        : useBodyweight
        ? '${data.bodyweightReps}'
        : formatCompactVolume(data.volumeKg);
    final unit = data == null
        ? ''
        : useBodyweight
        ? 'bw reps'
        : 'kg-reps';
    final delta = data == null
        ? null
        : useBodyweight
        ? computePercentDelta(
            data.bodyweightReps.toDouble(),
            data.previousBodyweightReps.toDouble(),
          )
        : computePercentDelta(data.volumeKg, data.previousVolumeKg);
    return VolumeTrendMetrics(
      mode: mode,
      title: useBodyweight ? 'Bodyweight reps' : 'Training volume',
      valueText: valueText,
      unit: unit,
      delta: delta,
      trendValues: trendValues,
      currentRaw: data == null
          ? 0
          : (useBodyweight ? data.bodyweightReps.toDouble() : data.volumeKg),
      previousRaw: data == null
          ? 0
          : (useBodyweight
                ? data.previousBodyweightReps.toDouble()
                : data.previousVolumeKg),
      hasOnlyBodyweightActivity: hasOnlyBodyweight,
      bodyweightRepsThisWeek: data?.bodyweightReps ?? 0,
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
    this.onOpenVolume,
    this.onOpenTrainingOutput,
    this.onOpenProgress,
    super.key,
  });

  final HomeWeeklySummary? summary;
  final bool unavailable;
  final ValueChanged<Rect?>? onOpenVolume;
  final ValueChanged<Rect?>? onOpenTrainingOutput;
  final VoidCallback? onOpenProgress;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final data = summary;
    final volume = VolumeTrendMetrics.fromSummary(data);

    final sessionsDelta = data == null
        ? null
        : computeSignedIntDelta(data.sessions - data.previousSessions);
    final setsDelta = data == null
        ? null
        : computeSignedIntDelta(data.totalSets - data.previousTotalSets);

    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;

    final volumeCard = Builder(
      builder: (cardContext) => DashboardCard(
        key: const Key('home-volume-card'),
        onTap: () {
          if (onOpenVolume != null) {
            onOpenVolume!(captureWidgetRect(cardContext));
          } else {
            onOpenProgress?.call();
          }
        },
        semanticLabel: 'Open volume trend details',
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
                    volume.title,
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
              volume.hasOnlyBodyweightActivity
                  ? 'No weighted sets · ${volume.bodyweightRepsThisWeek} bw reps'
                  : '8-week trend',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 10, color: colors.muted),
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
                          volume.valueText,
                          style: GymTypography.display(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                            height: 1,
                          ),
                        ),
                        if (volume.unit.isNotEmpty) ...[
                          const SizedBox(width: 3),
                          Text(
                            volume.unit,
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
                if (volume.delta != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    volume.delta!.text,
                    style: GymTypography.body(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: volume.delta!.positive
                          ? colors.green
                          : colors.accent,
                    ),
                  ),
                ],
              ],
            ),
            if (!stacked) const Spacer(),
            const SizedBox(height: 8),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: CustomPaint(
                painter: VolumeTrendPainter(
                  values: volume.trendValues,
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
    );

    final kpiCard = Builder(
      builder: (cardContext) => DashboardCard(
        key: const Key('home-kpi-card'),
        onTap: () {
          if (onOpenTrainingOutput != null) {
            onOpenTrainingOutput!(captureWidgetRect(cardContext));
          } else {
            onOpenProgress?.call();
          }
        },
        semanticLabel: 'Open weekly training output details',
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
              style: GymTypography.body(fontSize: 10, color: colors.muted),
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
            if (!stacked) const Spacer(),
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
                  : computePercentDelta(
                      data.totalReps.toDouble(),
                      data.previousTotalReps.toDouble(),
                    ),
            ),
            if (data == null && unavailable) ...[
              const SizedBox(height: 4),
              Text(
                'Unavailable',
                style: GymTypography.body(fontSize: 10, color: colors.muted),
              ),
            ],
          ],
        ),
      ),
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [volumeCard, const SizedBox(height: 12), kpiCard],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: volumeCard),
          const SizedBox(width: 12),
          Expanded(child: kpiCard),
        ],
      ),
    );
  }
}

class _CompactKpiRow extends StatelessWidget {
  const _CompactKpiRow({required this.label, required this.value, this.delta});

  final String label;
  final String value;
  final HomeMetricDelta? delta;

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

/// Builds normalized Mon-Sun bar items from [HomeWeeklySummary.dailyActivity].
List<WeekActivity> buildWeekActivityBars(HomeWeeklySummary? summary) {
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

/// Resolves the 0-based weekday index (`0 = Mon .. 6 = Sun`) for Today.
int resolveWeekHighlightIndex(HomeWeeklySummary? summary, DateTime now) {
  final daily = summary?.dailyActivity;
  if (daily != null && daily.length == 7) {
    final index = daily.indexWhere((d) => d.isToday);
    if (index >= 0) return index;
  }
  return now.toLocal().weekday - 1;
}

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
      builder: (cardContext) => DashboardCard(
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

/// Resolved day window for the consistency card and its zoomed detail screen.
///
/// During cold start (first 29 days since account creation / first workout),
/// Day 1 starts at index `0` and only elapsed days up to Today are included.
/// From Day 30 onward, switches to the rolling 30-day window.
@immutable
class ConsistencyWindow {
  const ConsistencyWindow({
    required this.days,
    required this.todayIndex,
    required this.daysSinceStart,
    required this.isColdStart,
  });

  final List<bool> days;
  final int todayIndex;
  final int daysSinceStart;
  final bool isColdStart;

  String get headerLabel =>
      isColdStart ? 'DAY $daysSinceStart OF 30' : 'LAST 30 DAYS';

  int get activeDays => days.where((d) => d).length;
}

ConsistencyWindow resolveConsistencyWindow(
  HomeConsistency? data, {
  DateTime? accountCreatedAtUtc,
  DateTime? now,
}) {
  final rawDays = data != null && data.last30Days.length == 30
      ? data.last30Days
      : List<bool>.filled(30, false);

  int effectiveDaysSinceStart;
  final backendDays = data?.daysSinceStart;
  if (backendDays != null && backendDays >= 1) {
    effectiveDaysSinceStart = backendDays;
  } else if (accountCreatedAtUtc != null) {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayDay = DateTime(localNow.year, localNow.month, localNow.day);
    final createdLocal = accountCreatedAtUtc.toLocal();
    final createdDay = DateTime(
      createdLocal.year,
      createdLocal.month,
      createdLocal.day,
    );
    var computed = math.max(1, todayDay.difference(createdDay).inDays + 1);
    final firstActiveIndex = rawDays.indexOf(true);
    if (firstActiveIndex >= 0) {
      computed = math.max(computed, 30 - firstActiveIndex);
    }
    effectiveDaysSinceStart = computed;
  } else {
    effectiveDaysSinceStart = 30;
  }

  final isColdStart = effectiveDaysSinceStart < 30;
  final visibleCount = isColdStart ? effectiveDaysSinceStart : 30;
  final visibleDays = rawDays.sublist(30 - visibleCount);

  return ConsistencyWindow(
    days: visibleDays,
    todayIndex: visibleCount - 1,
    daysSinceStart: effectiveDaysSinceStart,
    isColdStart: isColdStart,
  );
}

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

class VolumeTrendPainter extends CustomPainter {
  const VolumeTrendPainter({
    required this.values,
    required this.lineColor,
    required this.fillTop,
    required this.fillBottom,
    required this.baselineColor,
    this.strokeWidth = 2,
    this.showGrid = false,
    this.showPoints = false,
    this.pointFillColor,
    this.selectedIndex,
    this.topPadding = 8,
    this.bottomPadding = 6,
    this.horizontalPadding = 0,
  });

  final List<double> values;
  final Color lineColor;
  final Color fillTop;
  final Color fillBottom;
  final Color baselineColor;
  final double strokeWidth;
  final bool showGrid;
  final bool showPoints;
  final Color? pointFillColor;
  final int? selectedIndex;
  final double topPadding;
  final double bottomPadding;
  final double horizontalPadding;

  @override
  void paint(Canvas canvas, Size size) {
    final left = horizontalPadding;
    final right = math.max(left, size.width - horizontalPadding);
    final plotWidth = math.max(0.0, right - left);
    final baselineY = size.height - bottomPadding;

    if (showGrid) {
      final gridPaint = Paint()
        ..color = baselineColor
        ..strokeWidth = 1;
      for (final fraction in const [0.0, 0.5, 1.0]) {
        final y = topPadding + (baselineY - topPadding) * fraction;
        canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      }
    }

    if (values.isEmpty || values.every((v) => v <= 0)) {
      canvas.drawLine(
        Offset(left, baselineY),
        Offset(right, baselineY),
        Paint()
          ..color = baselineColor
          ..strokeWidth = 1.5,
      );
      return;
    }

    final maxVal = values.reduce(math.max);
    final scaleMax = maxVal <= 0 ? 1.0 : maxVal;
    final count = values.length;
    final usableHeight = math.max(1.0, baselineY - topPadding);
    final points = List<Offset>.generate(count, (i) {
      final x = count == 1 ? right : left + plotWidth * i / (count - 1);
      // Anchor strictly at zero baseline so visual heights stay proportional.
      final normalized = (values[i] / scaleMax).clamp(0.0, 1.0);
      final y = baselineY - normalized * usableHeight;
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
      ..lineTo(points.last.dx, baselineY)
      ..lineTo(points.first.dx, baselineY)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillTop, fillBottom],
        ).createShader(Rect.fromLTRB(0, topPadding, size.width, baselineY)),
    );
    canvas.drawLine(
      Offset(left, baselineY),
      Offset(right, baselineY),
      Paint()
        ..color = baselineColor
        ..strokeWidth = showGrid ? 1.4 : 1.0,
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    if (showPoints) {
      final activeIdx = (selectedIndex ?? (points.length - 1)).clamp(
        0,
        points.length - 1,
      );
      final activePoint = points[activeIdx];
      canvas.drawLine(
        Offset(activePoint.dx, activePoint.dy),
        Offset(activePoint.dx, baselineY),
        Paint()
          ..color = lineColor.withValues(alpha: 0.30)
          ..strokeWidth = 1.2,
      );
      final innerColor = pointFillColor ?? Colors.white;
      for (var i = 0; i < points.length; i++) {
        final p = points[i];
        final isSelected = i == activeIdx;
        if (isSelected) {
          canvas.drawCircle(
            p,
            9,
            Paint()..color = lineColor.withValues(alpha: 0.22),
          );
          canvas.drawCircle(p, 5, Paint()..color = lineColor);
          canvas.drawCircle(p, 2.2, Paint()..color = innerColor);
        } else {
          canvas.drawCircle(p, 3.2, Paint()..color = lineColor);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant VolumeTrendPainter old) =>
      old.values != values ||
      old.lineColor != lineColor ||
      old.fillTop != fillTop ||
      old.baselineColor != baselineColor ||
      old.strokeWidth != strokeWidth ||
      old.showGrid != showGrid ||
      old.showPoints != showPoints ||
      old.selectedIndex != selectedIndex;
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

@immutable
class HomeMetricDelta {
  const HomeMetricDelta(this.text, {required this.positive});
  final String text;
  final bool positive;
}

HomeMetricDelta? computePercentDelta(double current, double previous) {
  if (previous <= 0) {
    if (current <= 0) return null;
    return const HomeMetricDelta('New', positive: true);
  }
  final pct = ((current - previous) / previous * 100).round();
  if (pct == 0) return const HomeMetricDelta('0%', positive: true);
  return HomeMetricDelta('${pct > 0 ? '+' : ''}$pct%', positive: pct > 0);
}

HomeMetricDelta? computeSignedIntDelta(int diff) {
  if (diff == 0) return null;
  return HomeMetricDelta('${diff > 0 ? '+' : ''}$diff', positive: diff > 0);
}

String formatCompactVolume(double value) {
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
