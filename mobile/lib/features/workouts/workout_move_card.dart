import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

class WorkoutSetView {
  const WorkoutSetView({
    required this.reps,
    required this.loadKg,
    this.completed = false,
  });
  final int reps;
  final double? loadKg;
  final bool completed;
}

/// Reference exercise card shared by live logging and program editing.
class WorkoutMoveCard extends StatelessWidget {
  const WorkoutMoveCard({
    required this.name,
    required this.subtitle,
    required this.status,
    required this.sets,
    required this.onSetTap,
    required this.onAddSet,
    this.onRemoveSet,
    this.activeSetIndex,
    this.onRemove,
    this.setKeyPrefix = 'set',
    super.key,
  });

  final String name;
  final String subtitle;
  final String status;
  final List<WorkoutSetView> sets;
  final ValueChanged<int> onSetTap;
  final VoidCallback onAddSet;
  final VoidCallback? onRemoveSet;
  final VoidCallback? onRemove;
  final int? activeSetIndex;
  final String setKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final highlighted = status == 'Done' || status == 'Active';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                          letterSpacing: .36,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Remove $name',
                    onPressed: onRemove,
                    icon: Icon(Icons.close, size: 18, color: colors.muted),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: highlighted
                        ? colors.accent.withValues(alpha: .14)
                        : colors.fill,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: highlighted
                          ? colors.accent.withValues(alpha: .3)
                          : colors.hairline,
                    ),
                  ),
                  child: Text(
                    status,
                    style: GymTypography.display(
                      fontSize: 10,
                      color: highlighted ? colors.accent : colors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.track),
          SizedBox(
            height:
                105 +
                math.max(0.0, MediaQuery.textScalerOf(context).scale(1) - 1) *
                    150,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
              children: [
                for (var index = 0; index < sets.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _SetChip(
                      key: Key('$setKeyPrefix-$index'),
                      index: index,
                      set: sets[index],
                      active: activeSetIndex == index,
                      onTap: () => onSetTap(index),
                    ),
                  ),
                InkWell(
                  onTap: onAddSet,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.text.withValues(alpha: .12),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '+',
                          style: GymTypography.body(
                            fontSize: 22,
                            color: colors.accent,
                            height: 1,
                          ),
                        ),
                        Text(
                          'SET',
                          style: GymTypography.display(
                            fontSize: 10,
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (onRemoveSet != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: InkWell(
                      onTap: onRemoveSet,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 62,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.text.withValues(alpha: .12),
                          ),
                        ),
                        child: Text(
                          '− SET',
                          style: GymTypography.display(
                            fontSize: 10,
                            color: colors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WorkoutSetEditResult {
  const WorkoutSetEditResult(this.reps, this.loadKg, this.completed);
  final int reps;
  final double? loadKg;
  final bool completed;
}

Future<WorkoutSetEditResult?> showWorkoutSetEditor(
  BuildContext context, {
  required String exerciseName,
  required int setNumber,
  required WorkoutSetView initial,
  bool allowCompletion = true,
}) async {
  final reps = TextEditingController(text: '${initial.reps}');
  final load = TextEditingController(text: initial.loadKg?.toString() ?? '');
  var completed = initial.completed;
  String? error;
  final result = await showModalBottomSheet<WorkoutSetEditResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, update) {
        final colors = sheetContext.gym;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            0,
            22,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 22,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.text.withValues(alpha: .12)),
              boxShadow: [
                BoxShadow(
                  color: colors.accent.withValues(alpha: .12),
                  blurRadius: 28,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.text.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SET $setNumber',
                            style: GymTypography.display(
                              fontSize: 9,
                              color: colors.accent,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            exerciseName,
                            style: GymTypography.display(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close set editor',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _SetInput(
                        label: 'WEIGHT',
                        unit: 'KG',
                        controller: load,
                        decimal: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SetInput(
                        label: 'REPETITIONS',
                        unit: 'REPS',
                        controller: reps,
                        decimal: false,
                      ),
                    ),
                  ],
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error!,
                      style: GymTypography.body(color: colors.accent),
                    ),
                  ),
                const SizedBox(height: 14),
                if (allowCompletion)
                  _EditorActionButton(
                    text: completed ? '✓ SET COMPLETED' : 'MARK SET COMPLETE',
                    filled: false,
                    onTap: () => update(() => completed = !completed),
                  ),
                const SizedBox(height: 8),
                _EditorActionButton(
                  text: 'DONE',
                  filled: true,
                  onTap: () {
                    final r = int.tryParse(reps.text);
                    final l = load.text.trim().isEmpty
                        ? null
                        : double.tryParse(load.text);
                    if (r == null ||
                        r < 1 ||
                        r > 500 ||
                        (load.text.trim().isNotEmpty && l == null) ||
                        (l != null &&
                            (l < 0 ||
                                l > 1000 ||
                                (l * 100).roundToDouble() != l * 100))) {
                      update(
                        () => error =
                            'Use 1–500 reps and 0–1000 kg with up to two decimals.',
                      );
                      return;
                    }
                    Navigator.pop(
                      sheetContext,
                      WorkoutSetEditResult(r, l, completed),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  reps.dispose();
  load.dispose();
  return result;
}

class _EditorActionButton extends StatelessWidget {
  const _EditorActionButton({
    required this.text,
    required this.filled,
    required this.onTap,
  });
  final String text;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(filled ? 16 : 14),
      child: Container(
        height: filled ? 52 : 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(filled ? 16 : 14),
          color: filled ? colors.accent : colors.fill,
          border: filled ? null : Border.all(color: colors.hairline),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .35),
                    blurRadius: 20,
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          style: GymTypography.display(
            fontSize: filled ? 13 : 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: filled ? colors.onAccent : colors.accent,
          ),
        ),
      ),
    );
  }
}

class _SetInput extends StatelessWidget {
  const _SetInput({
    required this.label,
    required this.unit,
    required this.controller,
    required this.decimal,
  });
  final String label;
  final String unit;
  final TextEditingController controller;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GymTypography.display(
            fontSize: 9,
            color: colors.muted,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 7),
        Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.text.withValues(alpha: .12)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: decimal,
                  ),
                  style: GymTypography.display(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                  decoration: const InputDecoration(hintText: '0'),
                ),
              ),
              Text(
                unit,
                style: GymTypography.display(
                  fontSize: 10,
                  color: colors.accent,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SetChip extends StatelessWidget {
  const _SetChip({
    required this.index,
    required this.set,
    required this.active,
    required this.onTap,
    super.key,
  });
  final int index;
  final WorkoutSetView set;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final completed = set.completed;
    final foreground = completed
        ? colors.onAccent
        : active
        ? colors.accent
        : colors.text;
    final weight = set.loadKg == null
        ? 'BW'
        : set.loadKg == set.loadKg!.roundToDouble()
        ? '${set.loadKg!.toInt()}kg'
        : '${set.loadKg}kg';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: completed
              ? colors.accent
              : active
              ? colors.accent.withValues(alpha: .13)
              : colors.fill,
          border: Border.all(
            color: completed
                ? colors.accent
                : active
                ? colors.accent.withValues(alpha: .42)
                : colors.track,
          ),
          boxShadow: completed
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: .34),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              completed ? '✓' : 'SET ${index + 1}',
              style: GymTypography.display(
                fontSize: 9,
                color: completed || active ? foreground : colors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              weight,
              style: GymTypography.display(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
            Text(
              '×${set.reps}',
              style: GymTypography.display(
                fontSize: 10,
                color: completed ? colors.onAccent : colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
