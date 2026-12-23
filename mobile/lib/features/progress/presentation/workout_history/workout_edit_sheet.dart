import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/progress_models.dart';
import '../../../workouts/domain/workout_set_validation.dart';
import '../progress_formatters.dart';

class WorkoutEditSheet extends StatefulWidget {
  const WorkoutEditSheet({
    required this.initialSets,
    required this.exerciseLabels,
    required this.onSave,
    this.imperial = false,
    super.key,
  });

  final List<WorkoutHistorySet> initialSets;
  final Map<String, String> exerciseLabels;
  final Future<void> Function(List<WorkoutHistorySet>) onSave;
  final bool imperial;

  @override
  State<WorkoutEditSheet> createState() => _WorkoutEditSheetState();
}

class _WorkoutEditSheetState extends State<WorkoutEditSheet> {
  late final _sets = widget.initialSets.toList();
  bool _saving = false;
  String? _error;

  Future<void> _editSet(int index) async {
    final set = _sets[index];
    final updated = await showDialog<(int, double?)>(
      context: context,
      builder: (_) => _EditSetDialog(
        initialReps: set.repetitions,
        initialLoadKg: set.loadKg,
        imperial: widget.imperial,
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _sets[index] = WorkoutHistorySet(set.exerciseId, updated.$1, updated.$2);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving || _sets.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(List.unmodifiable(_sets));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save changes. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'EDIT WORKOUT',
                  textAlign: TextAlign.center,
                  style: GymTypography.display(fontSize: 22),
                ),
                if (_error case final error?)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const Key('edit-workout-sheet-error'),
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        error,
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ),
                for (final (index, set) in _sets.indexed)
                  ListTile(
                    enabled: !_saving,
                    title: Text(
                      formatExerciseDisplayName(
                        set.exerciseId,
                        widget.exerciseLabels,
                      ),
                    ),
                    subtitle: Text(
                      '${set.repetitions} ${set.repetitions == 1 ? 'rep' : 'reps'} · ${formatSetLoad(set.loadKg, imperial: widget.imperial)}',
                    ),
                    onTap: _saving ? null : () => _editSet(index),
                    trailing: IconButton(
                      tooltip: 'Remove set',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _sets.removeAt(index);
                              _error = null;
                            }),
                    ),
                  ),
                if (_sets.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'A workout needs at least one set. Close to cancel or delete the workout.',
                    key: const Key('edit-workout-empty-hint'),
                    textAlign: TextAlign.center,
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: _sets.isEmpty || _saving ? null : _save,
                  child: Text(_saving ? 'SAVING…' : 'SAVE CHANGES'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({
    required this.initialReps,
    required this.initialLoadKg,
    required this.imperial,
  });

  final int initialReps;
  final double? initialLoadKg;
  final bool imperial;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late final TextEditingController _reps;
  late final TextEditingController _load;
  String? _repsError;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _reps = TextEditingController(text: '${widget.initialReps}');
    _load = TextEditingController(
      text: widget.initialLoadKg == null
          ? ''
          : formatWeightInput(widget.initialLoadKg!, imperial: widget.imperial),
    );
  }

  @override
  void dispose() {
    _reps.dispose();
    _load.dispose();
    super.dispose();
  }

  void _apply() {
    final result = validateWorkoutSetInput(
      _reps.text,
      _load.text,
      imperial: widget.imperial,
      initialLoadKg: widget.initialLoadKg,
    );
    if (!result.isValid) {
      setState(() {
        _repsError = result.repsError;
        _loadError = result.loadError;
      });
      return;
    }
    Navigator.pop(context, (result.repetitions!, result.loadKg));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Edit set'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reps,
            keyboardType: TextInputType.number,
            onChanged: (_) {
              if (_repsError != null) setState(() => _repsError = null);
            },
            decoration: InputDecoration(
              labelText: 'Repetitions',
              errorText: _repsError,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _load,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              if (_loadError != null) setState(() => _loadError = null);
            },
            decoration: InputDecoration(
              labelText:
                  'Load ${weightUnit(imperial: widget.imperial)} (blank for bodyweight)',
              errorText: _loadError,
              errorMaxLines: 2,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _apply,
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
