import 'package:flutter/material.dart';

import '../../../../core/storage/local_workout_repository.dart';
import '../../../../core/sync/workout_sync_service.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/set_count_label.dart';
import '../../../../core/widgets/dashboard_components.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/progress_models.dart';
import '../progress_formatters.dart';

class WorkoutHistoryCard extends StatelessWidget {
  const WorkoutHistoryCard({
    required this.workouts,
    required this.pendingWorkouts,
    required this.syncState,
    required this.isLoading,
    required this.hasError,
    required this.hasProgress,
    required this.notice,
    required this.onRetryPending,
    required this.onOpenWorkouts,
    required this.onSelect,
    this.imperial = false,
    super.key,
  });

  final List<WorkoutHistory> workouts;
  final List<QueuedWorkoutOperation> pendingWorkouts;
  final WorkoutSyncState syncState;
  final bool isLoading;
  final bool hasError;
  final bool hasProgress;
  final String? notice;
  final VoidCallback onRetryPending;
  final VoidCallback? onOpenWorkouts;
  final ValueChanged<WorkoutHistory> onSelect;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final deleting = {
      for (final entry in pendingWorkouts)
        if (entry.method == 'DELETE') entry.workoutId,
    };
    return DashboardCard(
      key: const Key('progress-workout-history-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'WORKOUT HISTORY',
            style: GymTypography.display(fontSize: 20, color: colors.text),
          ),
          const SizedBox(height: 12),
          for (final pending in pendingWorkouts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: Text(switch (pending.method) {
                    'POST' => 'Workout saved locally',
                    'DELETE' => 'Workout deletion pending',
                    _ => 'Workout edit pending',
                  }),
                  subtitle: Text(_pendingSubtitle(pending)),
                  trailing: pending.method == 'POST'
                      ? Text(
                          'Sync to share',
                          key: Key(
                            'pending-sync-to-share-${pending.operationId}',
                          ),
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        )
                      : null,
                  onTap: onRetryPending,
                ),
              ),
            ),
          if (notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  notice!,
                  key: const Key('progress-history-notice'),
                  style: GymTypography.body(color: colors.accent),
                ),
              ),
            ),
          if (workouts.isEmpty) ...[
            Text(
              hasError
                  ? 'Workout history is unavailable.'
                  : isLoading
                  ? 'Loading workout history…'
                  : 'No completed workouts yet. Log a workout to start tracking progress.',
              style: GymTypography.body(color: colors.muted),
            ),
            if (!isLoading && !hasError && hasProgress) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('progress-start-workout'),
                onPressed: onOpenWorkouts,
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.fitness_center),
                label: const Text('Start Workout'),
              ),
            ],
          ],
          for (final workout in workouts.where((w) => !deleting.contains(w.id)))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _WorkoutHistoryTile(
                workout: workout,
                imperial: imperial,
                onTap: () => onSelect(workout),
              ),
            ),
        ],
      ),
    );
  }

  String _pendingSubtitle(QueuedWorkoutOperation pending) {
    if (syncState.isSyncing) {
      return 'Syncing…';
    }
    if (!syncState.isOnline) {
      return 'Offline · Will sync on reconnect';
    }
    if (WorkoutSyncService.isPermanentErrorText(pending.lastError) ||
        pending.attemptCount >= WorkoutSyncService.defaultMaxAutoRetries) {
      return 'Retry limit reached · Tap to retry';
    }
    if (pending.lastError != null) {
      return 'Sync delayed · Retrying automatically (Tap to retry)';
    }
    return 'Waiting to sync';
  }
}

class _WorkoutHistoryTile extends StatelessWidget {
  const _WorkoutHistoryTile({
    required this.workout,
    required this.imperial,
    required this.onTap,
  });

  final WorkoutHistory workout;
  final bool imperial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateLabel = workout.performedAtUtc
        .toLocal()
        .toString()
        .split(' ')
        .first;
    final programName = workout.programName?.trim();
    final hasProgramName = programName != null && programName.isNotEmpty;
    final totalReps = workout.sets.fold<int>(
      0,
      (sum, set) => sum + set.repetitions,
    );
    final muscles = <String>[];
    for (final set in workout.sets) {
      final group = set.primaryMuscleGroup?.trim();
      if (group != null && group.isNotEmpty && !muscles.contains(group)) {
        muscles.add(group);
      }
    }
    final hasWeightedSet = workout.sets.any((set) => set.loadKg != null);
    final totalVolumeKg = workout.sets.fold<double>(
      0,
      (sum, set) =>
          sum + (set.loadKg == null ? 0 : set.loadKg! * set.repetitions),
    );
    final badgeText = !hasWeightedSet
        ? 'BW'
        : '${formatCompactAxisValue(weightForDisplay(totalVolumeKg, imperial: imperial))} ${volumeUnit(imperial: imperial)}';
    final title = hasProgramName ? programName : dateLabel;
    return WorkoutTile(
      title: title,
      subtitleParts: [
        formatSetCount(workout.sets.length),
        '$totalReps ${totalReps == 1 ? 'rep' : 'reps'}',
        if (muscles.isNotEmpty) muscles.join(', '),
        if (hasProgramName) dateLabel,
      ],
      badgeText: badgeText,
      completed: true,
      semanticLabel: '$title, ${formatSetCount(workout.sets.length)}',
      onTap: onTap,
    );
  }
}
