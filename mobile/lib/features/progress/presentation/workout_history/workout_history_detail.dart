import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/set_count_label.dart';
import '../../../workouts/presentation/widgets/workout_move_card.dart';
import '../../domain/progress_models.dart';
import '../progress_formatters.dart';
import 'workout_sharing_dialog.dart';

class WorkoutHistoryDetail extends StatelessWidget {
  const WorkoutHistoryDetail({
    required this.workout,
    required this.exerciseLabels,
    required this.onBack,
    required this.onDelete,
    required this.onEdit,
    this.notice,
    this.imperial = false,
    super.key,
  });

  final WorkoutHistory workout;
  final Map<String, String> exerciseLabels;
  final String? notice;
  final bool imperial;
  final VoidCallback onBack;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  bool get _shareLocked =>
      workout.performedAtUtc.toUtc().isAfter(DateTime.now().toUtc());

  /// Groups the flat set list by exercise (first-appearance order) so the
  /// details mirror the live-logging exercise cards.
  List<_DetailExerciseGroup> _groups() {
    final groups = <String, _DetailExerciseGroup>{};
    for (final set in workout.sets) {
      final name = set.exerciseName?.trim().isNotEmpty == true
          ? set.exerciseName!.trim()
          : formatExerciseDisplayName(set.exerciseId, exerciseLabels);
      final group = groups.putIfAbsent(
        '${set.exerciseId}|$name',
        () => _DetailExerciseGroup(name),
      );
      group.sets.add(set);
      if (group.muscle == null &&
          set.primaryMuscleGroup?.trim().isNotEmpty == true) {
        group.muscle = set.primaryMuscleGroup!.trim();
      }
    }
    return groups.values.toList();
  }

  Widget _headerAction({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    required GymColors colors,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(icon),
      color: colors.text,
      disabledColor: colors.muted.withValues(alpha: .5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final workoutId = workout.id;
    final groups = _groups();
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('workout-detail-back'),
                    onPressed: onBack,
                    tooltip: 'Back to progress',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.chevron_left),
                    color: colors.text,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'WORKOUT DETAILS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  if (workoutId != null) ...[
                    _headerAction(
                      key: const Key('workout-edit-button'),
                      tooltip: 'Edit workout',
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                      colors: colors,
                    ),
                    _headerAction(
                      key: const Key('workout-delete-button'),
                      tooltip: 'Delete workout',
                      icon: Icons.delete_outline,
                      onPressed: onDelete,
                      colors: colors,
                    ),
                    _headerAction(
                      key: const Key('workout-share-button'),
                      tooltip: 'Share workout',
                      icon: Icons.share_outlined,
                      onPressed: _shareLocked
                          ? null
                          : () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  WorkoutSharingDialog(workoutId: workoutId),
                            ),
                      colors: colors,
                    ),
                  ] else
                    _headerAction(
                      key: const Key('workout-sync-to-share'),
                      tooltip: 'Sync to share',
                      icon: Icons.cloud_upload_outlined,
                      onPressed: null,
                      colors: colors,
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const Key('workout-detail-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  Text(
                    workout.performedAtUtc
                        .toLocal()
                        .toString()
                        .split('.')
                        .first,
                    style: GymTypography.body(color: colors.muted),
                  ),
                  if (workoutId == null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Saved locally and private until synced.',
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                  if (notice != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const Key('workout-detail-notice'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: colors.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                notice!,
                                style: GymTypography.body(color: colors.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  for (final (index, group) in groups.indexed)
                    WorkoutMoveCard(
                      imperial: imperial,
                      key: Key('workout-detail-exercise-$index'),
                      name: group.name,
                      subtitle: [
                        formatSetCount(group.sets.length),
                        ?group.muscle,
                      ].join(' · '),
                      status: 'Done',
                      sets: [
                        for (final set in group.sets)
                          WorkoutSetView(
                            reps: set.repetitions,
                            loadKg: set.loadKg,
                            completed: true,
                          ),
                      ],
                      setKeyPrefix: 'workout-detail-set-$index',
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailExerciseGroup {
  _DetailExerciseGroup(this.name);

  final String name;
  final List<WorkoutHistorySet> sets = [];
  String? muscle;
}
