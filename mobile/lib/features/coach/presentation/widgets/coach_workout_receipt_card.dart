import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/local_workout_repository.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../application/coach_models.dart';

final _pendingWritesProvider = StreamProvider.autoDispose
    .family<List<QueuedWorkoutOperation>, String>(
      (ref, owner) => ref
          .watch(localWorkoutRepositoryProvider)
          .watchPendingWritesFor(owner),
    );

class CoachWorkoutReceiptCard extends ConsumerWidget {
  const CoachWorkoutReceiptCard({
    required this.receipt,
    this.ownerUid,
    super.key,
  });

  final CoachWorkoutReceipt receipt;
  final String? ownerUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.gym;
    final imperial = ref.watch(useImperialUnitsProvider);
    final owner = ownerUid;
    final pending = owner == null
        ? null
        : ref.watch(_pendingWritesProvider(owner)).value;
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(receipt.workoutDate);
    final status = pending == null
        ? 'Saved on this device'
        : pending.any((write) => write.operationId == receipt.operationId)
        ? 'Saved on this device · Sync pending'
        : 'Synced';

    return Container(
      key: const Key('coach-workout-receipt'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.green.withValues(alpha: .4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_outline, color: colors.green, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your workout was saved.',
                  style: GymTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$date · $status',
            style: GymTypography.body(fontSize: 12, color: colors.muted),
          ),
          for (final exercise in receipt.exercises) ...[
            const SizedBox(height: 14),
            Text(
              exercise.name,
              style: GymTypography.body(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(),
                1: FlexColumnWidth(),
                2: FlexColumnWidth(1.3),
              },
              children: [
                _row(context, 'Sets', 'Reps', 'Load', header: true),
                for (final group in _groupSets(exercise.sets))
                  _row(
                    context,
                    group.first == group.last
                        ? '${group.first}'
                        : '${group.first}–${group.last}',
                    '${group.set.reps}',
                    group.set.loadKg == null
                        ? '—'
                        : formatWeightLoad(
                            group.set.loadKg!,
                            imperial: imperial,
                          ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  TableRow _row(
    BuildContext context,
    String sets,
    String reps,
    String load, {
    bool header = false,
  }) {
    final colors = context.gym;
    return TableRow(
      decoration: header ? BoxDecoration(color: colors.fill) : null,
      children: [
        for (final label in [sets, reps, load])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Text(
              label,
              style: GymTypography.body(
                fontSize: 12,
                color: header ? colors.muted : colors.text,
              ),
            ),
          ),
      ],
    );
  }

  Iterable<({int first, int last, CoachReceiptSet set})> _groupSets(
    List<CoachReceiptSet> sets,
  ) sync* {
    var first = 0;
    for (var next = 1; next <= sets.length; next++) {
      if (next == sets.length || sets[next] != sets[first]) {
        yield (first: first + 1, last: next, set: sets[first]);
        first = next;
      }
    }
  }
}
