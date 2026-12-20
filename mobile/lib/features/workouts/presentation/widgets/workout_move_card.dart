import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/workout_set_validation.dart';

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
    this.onSetTap,
    this.onAddSet,
    this.onRemoveSet,
    this.activeSetIndex,
    this.onRemove,
    this.setKeyPrefix = 'set',
    this.imperial = false,
    super.key,
  });

  final String name;
  final String subtitle;
  final String status;
  final List<WorkoutSetView> sets;

  /// Null renders the set chips read-only (for example in workout details).
  final ValueChanged<int>? onSetTap;

  /// Null hides the `+ SET` chip.
  final VoidCallback? onAddSet;
  final VoidCallback? onRemoveSet;
  final VoidCallback? onRemove;
  final int? activeSetIndex;
  final String setKeyPrefix;
  final bool imperial;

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
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                      ],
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
                      imperial: imperial,
                      key: Key('$setKeyPrefix-$index'),
                      index: index,
                      set: sets[index],
                      active: activeSetIndex == index,
                      onTap: onSetTap == null ? null : () => onSetTap!(index),
                    ),
                  ),
                if (onAddSet != null)
                  Semantics(
                    button: true,
                    label: 'Add set',
                    child: InkWell(
                      key: Key('$setKeyPrefix-add'),
                      onTap: onAddSet,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 62,
                          minHeight: 48,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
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
                  ),
                if (onRemoveSet != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Semantics(
                      button: true,
                      label: 'Remove set',
                      child: InkWell(
                        onTap: onRemoveSet,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 62,
                            minHeight: 48,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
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
  bool imperial = false,
}) {
  return showModalBottomSheet<WorkoutSetEditResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _WorkoutSetEditorSheet(
      exerciseName: exerciseName,
      setNumber: setNumber,
      initial: initial,
      allowCompletion: allowCompletion,
      imperial: imperial,
    ),
  );
}

class _WorkoutSetEditorSheet extends StatefulWidget {
  const _WorkoutSetEditorSheet({
    required this.exerciseName,
    required this.setNumber,
    required this.initial,
    required this.allowCompletion,
    required this.imperial,
  });

  final String exerciseName;
  final int setNumber;
  final WorkoutSetView initial;
  final bool allowCompletion;
  final bool imperial;

  @override
  State<_WorkoutSetEditorSheet> createState() => _WorkoutSetEditorSheetState();
}

class _WorkoutSetEditorSheetState extends State<_WorkoutSetEditorSheet> {
  late final TextEditingController _reps;
  late final TextEditingController _load;
  late bool _completed;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reps = TextEditingController(text: '${widget.initial.reps}');
    final initialLoad = widget.initial.loadKg;
    _load = TextEditingController(
      text: initialLoad == null
          ? ''
          : formatWeightInput(initialLoad, imperial: widget.imperial),
    );
    _completed = widget.initial.completed;
  }

  @override
  void dispose() {
    _reps.dispose();
    _load.dispose();
    super.dispose();
  }

  void _submit({bool? completedOverride}) {
    final result = validateWorkoutSetInput(
      _reps.text,
      _load.text,
      imperial: widget.imperial,
      initialLoadKg: widget.initial.loadKg,
    );
    if (!result.isValid) {
      setState(() => _error = result.repsError ?? result.loadError);
      return;
    }
    Navigator.pop(
      context,
      WorkoutSetEditResult(
        result.repetitions!,
        result.loadKg,
        completedOverride ?? _completed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        MediaQuery.viewInsetsOf(context).bottom + 22,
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
        child: SingleChildScrollView(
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
                          'SET ${widget.setNumber}',
                          style: GymTypography.display(
                            fontSize: 9,
                            color: colors.accent,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          widget.exerciseName,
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
                    onPressed: () => Navigator.pop(context),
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
                      unit: weightUnit(imperial: widget.imperial).toUpperCase(),
                      controller: _load,
                      decimal: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SetInput(
                      label: 'REPETITIONS',
                      unit: 'REPS',
                      controller: _reps,
                      decimal: false,
                    ),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: GymTypography.body(color: colors.accent),
                  ),
                ),
              const SizedBox(height: 14),
              if (widget.allowCompletion)
                _EditorActionButton(
                  key: const Key('set-editor-complete-toggle'),
                  text: _completed ? '✓ SET COMPLETED' : 'MARK SET COMPLETE',
                  filled: false,
                  onTap: () => _submit(completedOverride: !_completed),
                ),
              const SizedBox(height: 8),
              _EditorActionButton(text: 'DONE', filled: true, onTap: _submit),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorActionButton extends StatelessWidget {
  const _EditorActionButton({
    required this.text,
    required this.filled,
    required this.onTap,
    super.key,
  });
  final String text;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(filled ? 16 : 14),
        child: Container(
          constraints: BoxConstraints(minHeight: filled ? 52 : 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
            textAlign: TextAlign.center,
            style: GymTypography.display(
              fontSize: filled ? 13 : 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              color: filled ? Colors.white : colors.accent,
            ),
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
          constraints: const BoxConstraints(minHeight: 70),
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
    required this.imperial,
    super.key,
  });
  final int index;
  final WorkoutSetView set;
  final bool active;
  final VoidCallback? onTap;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final completed = set.completed;
    final foreground = completed
        ? Colors.white
        : active
        ? colors.accent
        : colors.text;
    final loadKg = set.loadKg;
    final weight = loadKg == null
        ? 'BW'
        : formatWeightLoad(loadKg, imperial: imperial).replaceFirst(' ', '');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minWidth: 76),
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
                color: completed ? Colors.white : colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
