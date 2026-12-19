import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

import '../../domain/profile_training_metrics.dart';
import '../../domain/weight_formatters.dart';
import 'profile_card.dart';

class ProfileTrainingStats extends StatelessWidget {
  const ProfileTrainingStats({
    super.key,
    required this.workoutCount,
    required this.streak,
    required this.volume,
  });

  final int workoutCount;
  final int streak;
  final String volume;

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
                _MetricChip(value: volume, label: 'Volume · 8w'),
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
                  child: _MetricChip(value: volume, label: 'Volume · 8w'),
                ),
              ],
            ),
    );
  }
}

class ProfilePersonalRecords extends StatelessWidget {
  const ProfilePersonalRecords({
    super.key,
    required this.records,
    required this.exerciseNames,
    required this.imperial,
  });

  final Iterable<ProfileRecord> records;
  final Map<String, String> exerciseNames;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: ProfileCard(
        child: Column(
          children: [
            const SectionHeading(
              title: 'Personal Records',
              trailing: 'All time',
            ),
            const SizedBox(height: 12),
            if (records.isEmpty)
              Text(
                'No records yet',
                style: GymTypography.body(color: colors.muted),
              ),
            for (final record
                in (records.toList()
                      ..sort((a, b) => b.performedAt.compareTo(a.performedAt)))
                    .take(4))
              _RecordRow(
                name:
                    exerciseNames[record.exerciseId] ??
                    record.exerciseId.replaceAll('-', ' '),
                value: _recordValue(record, imperial: imperial),
                date: record.performedAt.toLocal().toString().split(' ').first,
              ),
          ],
        ),
      ),
    );
  }

  String _recordValue(ProfileRecord record, {required bool imperial}) {
    if (record.unit == 'kg') {
      return formatWeightLoad(record.value, imperial: imperial);
    }
    final value = record.value == record.value.roundToDouble()
        ? record.value.toInt().toString()
        : record.value.toString();
    return '$value ${record.unit}';
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.value, required this.label});

  final String value;
  final String label;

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
              value,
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
  });

  final String name;
  final String value;
  final String date;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.track)),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events_outlined, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: GymTypography.display(fontSize: 14, color: colors.text),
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
                style: GymTypography.body(fontSize: 10, color: colors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
