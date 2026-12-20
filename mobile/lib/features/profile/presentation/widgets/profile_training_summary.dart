import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../../progress/domain/progress_models.dart';
import '../../../progress/presentation/metrics/progress_record_widgets.dart';
import '../../domain/profile_training_metrics.dart';
import '../../domain/weight_formatters.dart';
import 'profile_card.dart';

class ProfileTrainingStats extends StatelessWidget {
  const ProfileTrainingStats({
    super.key,
    required this.workoutCount,
    required this.streak,
    required this.volume,
    this.volumeUnit = '',
  });

  final int workoutCount;
  final int streak;
  final String volume;
  final String volumeUnit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: MediaQuery.textScalerOf(context).scale(1) >= 1.5
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MetricChip(value: '$workoutCount', label: 'Workouts'),
                const SizedBox(height: 8),
                _MetricChip(value: '$streak', label: 'Streak'),
                const SizedBox(height: 8),
                _MetricChip(
                  value: volume,
                  label: 'Volume · 8w',
                  unit: volumeUnit,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: _MetricChip(value: '$workoutCount', label: 'Workouts'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricChip(value: '$streak', label: 'Streak'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricChip(
                    value: volume,
                    label: 'Volume · 8w',
                    unit: volumeUnit,
                  ),
                ),
              ],
            ),
    );
  }
}

class ProfilePersonalRecords extends StatelessWidget {
  const ProfilePersonalRecords({
    super.key,
    required this.progress,
    required this.exerciseNames,
    required this.unweightedExerciseIds,
    required this.imperial,
  });

  final ProgressData? progress;
  final Map<String, String> exerciseNames;
  final Set<String> unweightedExerciseIds;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final badgeFill = GymModeSwitch.selectedFill(context);
    final data = progress;
    final records = personalRecords(
      (data?.history ?? const <WorkoutHistory>[]).expand(
        (workout) => workout.sets.map(
          (set) => (
            exerciseId: set.exerciseId,
            repetitions: set.repetitions,
            loadKg: unweightedExerciseIds.contains(set.exerciseId)
                ? null
                : set.loadKg,
            performedAt: workout.performedAtUtc,
          ),
        ),
      ),
    ).toList()..sort((a, b) => b.performedAt.compareTo(a.performedAt));
    final recordsByExercise = <String, Map<String, ProfileRecord>>{};
    for (final record in records) {
      (recordsByExercise[record.exerciseId] ??= {})[record.unit] = record;
    }
    final metricsByExercise = {
      for (final metric in data?.metrics ?? const <ExerciseMetric>[])
        ?metric.exerciseId: metric,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: ProfileCard(
        child: Column(
          children: [
            SectionHeading(
              title: 'Personal Records',
              trailing: Container(
                constraints: const BoxConstraints(minHeight: 28),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: badgeFill,
                  borderRadius: BorderRadius.circular(
                    GymModeSwitch.optionRadius,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: badgeFill.withValues(alpha: .24),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  'All time',
                  style: GymTypography.display(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (records.isEmpty)
              Text(
                'No records yet',
                style: GymTypography.body(color: colors.muted),
              ),
            if (data != null)
              for (final entry in recordsByExercise.entries.take(4))
                _buildRecordRow(
                  context,
                  data,
                  entry.value,
                  metricsByExercise[entry.key],
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordRow(
    BuildContext context,
    ProgressData data,
    Map<String, ProfileRecord> records,
    ExerciseMetric? metric,
  ) {
    final load = records['kg'];
    final reps = records['reps']!;
    final record = load ?? reps;
    final id = record.exerciseId;
    final name = exerciseNames[id] ?? metric?.label ?? id.replaceAll('-', ' ');
    return _RecordRow(
      name: name,
      value: load == null
          ? '${reps.value.toInt()} reps'
          : formatWeightLoad(load.value, imperial: imperial),
      date: record.performedAt.toLocal().toString().split(' ').first,
      onTap: () => showExerciseRecordSheet(
        context,
        title: name,
        metrics: exerciseRecordMetrics(
          data,
          metric ?? ExerciseMetric(name, const [], exerciseId: id),
          periodWeeks: data.weeks.isEmpty ? 8 : data.weeks.length,
          imperial: imperial,
        ),
        showRepetitions: load == null,
        allowLoad: load != null,
        allTimeBest: (
          load: load == null
              ? null
              : weightForDisplay(load.value, imperial: imperial),
          reps: reps.value,
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.value, required this.label, this.unit = ''});

  final String value;
  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              unit.isEmpty || value == '?' ? value : '$value $unit',
              maxLines: 1,
              style: GymTypography.display(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.name,
    required this.value,
    required this.date,
    required this.onTap,
  });

  final String name;
  final String value;
  final String date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Ink(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.track)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(Icons.emoji_events_outlined, size: 18, color: colors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  style: GymTypography.display(
                    fontSize: 14,
                    color: colors.text,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    value,
                    style: GymTypography.display(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                    ),
                  ),
                  Text(
                    date,
                    style: GymTypography.body(
                      fontSize: 10,
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 18, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
