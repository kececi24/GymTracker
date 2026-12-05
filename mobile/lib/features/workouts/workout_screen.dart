import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import 'training_programs.dart';
import 'workout_library_screen.dart';
import 'workout_repository.dart';

class _LiveSet {
  _LiveSet(this.weight, this.reps, {this.completed = false});
  double weight;
  int reps;
  bool completed;
  _LiveSet copy() => _LiveSet(weight, reps, completed: completed);
}

class _LiveExercise {
  _LiveExercise(this.id, this.name, this.muscles, this.sets);
  final String id;
  String name;
  final String muscles;
  final List<_LiveSet> sets;
}

List<_LiveExercise> _initialExercises() => [];

class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key});

  @override
  ConsumerState<WorkoutScreen> createState() => WorkoutScreenState();
}

class WorkoutScreenState extends ConsumerState<WorkoutScreen>
    with WidgetsBindingObserver {
  List<_LiveExercise> _exercises = _initialExercises();
  int _plannedMinutes = 60;
  bool _running = false;
  bool _finished = false;
  bool _libraryOpen = false;
  final TextEditingController _nameController = TextEditingController(
    text: 'Workout',
  );
  final Stopwatch _stopwatch = Stopwatch();
  int _elapsedBase = 0;
  DateTime? _runStartedAt;
  int _runStartElapsed = 0;
  Timer? _ticker;
  List<TrainingProgram> _programs = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _catalogue = [];
  String? _versionId;
  String? _editId;
  String _draftId = DateTime.now().microsecondsSinceEpoch.toString();
  String? _notice;
  bool _loading = true;
  bool _saving = false;
  Future<void> _saveChain = Future<void>.value();
  WorkoutRepository get _repo => ref.read(workoutRepositoryProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_repo.sync());
    }
  }

  Future<void> _load() async {
    try {
      final drafts = await _repo.drafts();
      if (drafts.isNotEmpty && mounted)
        _restore(
          drafts.first.payload,
          drafts.first.draftId,
          drafts.first.workoutId,
        );
    } catch (_) {
      /* API data can still load without a local draft. */
    }
    try {
      final templates = await _repo.templates();
      final catalogue = await _repo.exercises();
      final programs = await _repo.programs();
      final history = await _repo.workouts();
      final owned = <TrainingProgram>[];
      for (final summary in programs) {
        final detail = await _repo.program(summary['id'] as String);
        owned.add(
          TrainingProgram.fromApi(
            Map<String, dynamic>.from(detail['currentVersion'] as Map),
            versionId: detail['currentVersionId'] as String,
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _programs = [
          ...templates.map((e) => TrainingProgram.fromApi(e)),
          ...owned,
        ];
        _history = history;
        _loading = false;
        _catalogue = catalogue;
      });
      unawaited(_repo.sync());
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _notice = 'Could not load programs. Retry when connected.';
        });
    }
  }

  void _restore(Map<String, dynamic> data, String id, String? workoutId) {
    setState(() {
      _draftId = id;
      _editId = workoutId;
      _nameController.text = data['name'] as String? ?? 'Workout';
      _versionId = data['versionId'] as String?;
      _plannedMinutes = data['plannedMinutes'] as int? ?? 60;
      _elapsedBase = data['elapsedSeconds'] as int? ?? 0;
      final lastRun = DateTime.tryParse(data['runStartedAt'] as String? ?? '');
      if (lastRun != null) {
        _elapsedBase += DateTime.now()
            .toUtc()
            .difference(lastRun.toUtc())
            .inSeconds
            .clamp(0, 86400);
      }
      _runStartedAt = null;
      _exercises = ((data['exercises'] as List?) ?? []).map((raw) {
        final e = raw as Map;
        return _LiveExercise(
          e['id'] as String,
          e['name'] as String,
          e['muscles'] as String,
          (e['sets'] as List)
              .map(
                (s) => _LiveSet(
                  ((s as Map)['weight'] as num).toDouble(),
                  s['reps'] as int,
                  completed: s['completed'] as bool,
                ),
              )
              .toList(),
        );
      }).toList();
    });
  }

  Future<void> _persist() {
    _saveChain = _saveChain.then((_) => _writeDraft());
    return _saveChain;
  }

  Future<void> _writeDraft() async {
    if (_exercises.isEmpty) return;
    try {
      await _repo.saveDraft(_draftId, {
        'name': _nameController.text,
        'versionId': _versionId,
        'plannedMinutes': _plannedMinutes,
        'elapsedSeconds': _running
            ? _runStartElapsed
            : _elapsedBase + _stopwatch.elapsed.inSeconds,
        'runStartedAt': _running
            ? _runStartedAt?.toUtc().toIso8601String()
            : null,
        'exercises': _exercises
            .map(
              (e) => {
                'id': e.id,
                'name': e.name,
                'muscles': e.muscles,
                'sets': e.sets
                    .map(
                      (s) => {
                        'weight': s.weight,
                        'reps': s.reps,
                        'completed': s.completed,
                      },
                    )
                    .toList(),
              },
            )
            .toList(),
      }, workoutId: _editId);
    } catch (_) {
      if (mounted) setState(() => _notice = 'Could not save local draft.');
    }
  }

  Future<void> _addExercise() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .7,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('CHOOSE EXERCISE'),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final exercise in _catalogue)
                      ListTile(
                        title: Text(exercise['name'] as String),
                        subtitle: Text(
                          exercise['primaryMuscleGroup'] as String,
                        ),
                        onTap: () => Navigator.pop(sheetContext, exercise),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _exercises.add(
        _LiveExercise(
          picked['id'] as String,
          picked['name'] as String,
          picked['primaryMuscleGroup'] as String,
          [_LiveSet(0, 10)],
        ),
      ),
    );
    unawaited(_persist());
  }

  Future<void> _editProgram(TrainingProgram? existing) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    final exercises = <Map<String, Object?>>[
      if (existing != null)
        for (var i = 0; i < existing.moves.length; i++)
          {
            'exerciseId': existing.exerciseIds[i],
            'targetSets': existing.targetSets[i],
            'targetReps': existing.targetReps[i],
            'targetLoadKg': existing.targetLoads[i],
            'restSeconds': null,
          },
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'CREATE PROGRAM' : 'EDIT PROGRAM',
                    style: GymTypography.display(
                      fontSize: 22,
                      color: sheetContext.gym.text,
                    ),
                  ),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  TextField(
                    controller: description,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 10),
                  for (final item in exercises)
                    ListTile(
                      title: Text(
                        _catalogue
                                .where((e) => e['id'] == item['exerciseId'])
                                .map((e) => e['name'] as String)
                                .firstOrNull ??
                            '${item['exerciseId']}',
                      ),
                      subtitle: Text(
                        '${item['targetSets']} sets · ${item['targetReps']} reps',
                      ),
                      onTap: () async {
                        final sets = TextEditingController(
                          text: '${item['targetSets']}',
                        );
                        final reps = TextEditingController(
                          text: '${item['targetReps']}',
                        );
                        final load = TextEditingController(
                          text: '${item['targetLoadKg'] ?? ''}',
                        );
                        final apply = await showDialog<bool>(
                          context: sheetContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Exercise targets'),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextField(
                                  controller: sets,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Sets',
                                  ),
                                ),
                                TextField(
                                  controller: reps,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Reps',
                                  ),
                                ),
                                TextField(
                                  controller: load,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Load kg (optional)',
                                  ),
                                ),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                        );
                        final s = int.tryParse(sets.text);
                        final r = int.tryParse(reps.text);
                        final l = load.text.isEmpty
                            ? null
                            : double.tryParse(load.text);
                        if (apply == true &&
                            s != null &&
                            s >= 1 &&
                            s <= 50 &&
                            r != null &&
                            r >= 1 &&
                            r <= 500 &&
                            (load.text.isEmpty ||
                                l != null && l >= 0 && l <= 1000)) {
                          update(() {
                            item['targetSets'] = s;
                            item['targetReps'] = r;
                            item['targetLoadKg'] = l;
                          });
                        }
                        sets.dispose();
                        reps.dispose();
                        load.dispose();
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => update(() => exercises.remove(item)),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDialog<Map<String, dynamic>>(
                        context: sheetContext,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Choose exercise'),
                          content: SizedBox(
                            width: 300,
                            height: 320,
                            child: ListView(
                              children: [
                                for (final exercise in _catalogue)
                                  ListTile(
                                    title: Text(exercise['name'] as String),
                                    onTap: () => Navigator.pop(ctx, exercise),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (picked != null) {
                        update(
                          () => exercises.add({
                            'exerciseId': picked['id'],
                            'targetSets': 3,
                            'targetReps': 10,
                            'targetLoadKg': null,
                            'restSeconds': null,
                          }),
                        );
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('ADD EXERCISE'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      if (name.text.trim().isEmpty || exercises.isEmpty) {
                        setState(
                          () =>
                              _notice = 'A program needs a name and exercise.',
                        );
                        return;
                      }
                      try {
                        await _repo.saveProgram({
                          'name': name.text.trim(),
                          'description': description.text.trim(),
                          'exercises': exercises,
                        }, id: existing?.id);
                        if (!sheetContext.mounted) return;
                        Navigator.pop(sheetContext);
                        await _load();
                      } catch (_) {
                        if (mounted)
                          setState(() => _notice = 'Could not save program.');
                      }
                    },
                    child: const Text('SAVE PROGRAM'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    name.dispose();
    description.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _stopwatch.stop();
    _nameController.dispose();
    super.dispose();
  }

  void _setRunning(bool value) {
    setState(() {
      _running = value;
      _finished = false;
      if (value) {
        _runStartElapsed = _elapsedBase + _stopwatch.elapsed.inSeconds;
        _runStartedAt = DateTime.now();
        _stopwatch.start();
        _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      } else {
        _runStartedAt = null;
        _stopwatch.stop();
        _ticker?.cancel();
        _ticker = null;
      }
    });
  }

  Future<void> _finish() async {
    final sets = <Map<String, Object?>>[];
    for (final exercise in _exercises) {
      for (final set in exercise.sets.where((set) => set.completed)) {
        if (set.reps < 1 ||
            set.reps > 500 ||
            set.weight < 0 ||
            set.weight > 1000 ||
            (set.weight * 100).roundToDouble() != set.weight * 100) {
          setState(
            () => _notice =
                'Use 1–500 reps and 0–1000 kg with at most two decimals.',
          );
          return;
        }
        sets.add({
          'exerciseId': exercise.id,
          'repetitions': set.reps,
          'loadKg': set.weight,
        });
      }
    }
    if (sets.isEmpty) {
      setState(() => _notice = 'Complete at least one set.');
      return;
    }
    _setRunning(false);
    await _persist();
    setState(() => _saving = true);
    try {
      await _repo.finish(
        draftId: _draftId,
        workoutId: _editId,
        body: {
          'performedAtUtc': DateTime.now().toUtc().toIso8601String(),
          'programVersionId': _versionId,
          'sets': sets,
        },
      );
      final pending = await _repo.pending();
      if (!mounted) return;
      setState(() {
        _finished = true;
        _notice = pending.isEmpty
            ? 'Workout synced.'
            : 'Saved locally. Sync pending.';
      });
      if (pending.isEmpty) _history = await _repo.workouts();
    } catch (_) {
      if (mounted) setState(() => _notice = 'Could not save locally. Retry.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    await _repo.deleteDraft(_draftId);
    _setRunning(false);
    _stopwatch.reset();
    _elapsedBase = 0;
    _runStartedAt = null;
    _nameController.text = 'Workout';
    setState(() {
      _exercises = _initialExercises();
      _finished = false;
      _versionId = null;
      _editId = null;
      _draftId = DateTime.now().microsecondsSinceEpoch.toString();
    });
  }

  Future<void> _loadProgram(TrainingProgram program) async {
    if (_exercises.isNotEmpty && !_finished) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace current draft?'),
          content: const Text('Your current workout draft will be discarded.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep draft'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true) return;
      await _repo.deleteDraft(_draftId);
    }
    _setRunning(false);
    _stopwatch.reset();
    _elapsedBase = 0;
    _runStartedAt = null;
    _nameController.text = program.name;
    setState(() {
      _plannedMinutes = program.minutes;
      _versionId = program.versionId;
      _draftId = DateTime.now().microsecondsSinceEpoch.toString();
      _exercises = [
        for (var i = 0; i < program.moves.length; i++)
          _LiveExercise(
            program.exerciseIds[i],
            program.moves[i],
            'Program exercise',
            List.generate(
              program.targetSets[i],
              (_) =>
                  _LiveSet(program.targetLoads[i] ?? 0, program.targetReps[i]),
            ),
          ),
      ];
      _finished = false;
      _libraryOpen = false;
    });
    unawaited(_persist());
  }

  void loadProgram(TrainingProgram program) => _loadProgram(program);

  (int, int)? get _activeSet {
    for (var i = 0; i < _exercises.length; i++) {
      for (var j = 0; j < _exercises[i].sets.length; j++) {
        if (!_exercises[i].sets[j].completed) return (i, j);
      }
    }
    return null;
  }

  void _logSet() {
    final active = _activeSet;
    if (active == null) return;
    setState(() => _exercises[active.$1].sets[active.$2].completed = true);
    if (!_running) _setRunning(true);
    unawaited(_persist());
  }

  String get _elapsed {
    final seconds = _elapsedBase + _stopwatch.elapsed.inSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(seconds ~/ 3600)}:${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
  }

  void _editSet(int exerciseIndex, int setIndex) {
    final exercise = _exercises[exerciseIndex];
    final set = exercise.sets[setIndex];
    final weight = TextEditingController(text: _weightText(set.weight));
    final reps = TextEditingController(text: '${set.reps}');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = sheetContext.gym;
        return StatefulBuilder(
          builder: (sheetContext, updateSheet) {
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
                                'SET ${setIndex + 1}',
                                style: GymTypography.display(
                                  fontSize: 9,
                                  color: colors.accent,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              Text(
                                exercise.name,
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
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                          tooltip: 'Close set editor',
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _editorField(
                            sheetContext,
                            'WEIGHT',
                            'KG',
                            weight,
                            true,
                            (value) {
                              setState(() {
                                set.weight = (double.tryParse(value) ?? 0)
                                    .clamp(0, double.infinity);
                                set.completed = false;
                              });
                              updateSheet(() {});
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _editorField(
                            sheetContext,
                            'REPETITIONS',
                            'REPS',
                            reps,
                            false,
                            (value) {
                              setState(() {
                                set.reps = (int.tryParse(value) ?? 0).clamp(
                                  0,
                                  9999,
                                );
                                set.completed = false;
                              });
                              updateSheet(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _actionButton(
                      sheetContext,
                      set.completed ? '✓ SET COMPLETED' : 'MARK SET COMPLETE',
                      onTap: () {
                        setState(() => set.completed = !set.completed);
                        updateSheet(() {});
                      },
                      filled: false,
                      key: const Key('toggle-set-complete'),
                    ),
                    const SizedBox(height: 8),
                    _actionButton(
                      sheetContext,
                      'DONE',
                      onTap: () => Navigator.pop(sheetContext),
                      filled: true,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      weight.dispose();
      reps.dispose();
      unawaited(_persist());
    });
  }

  Widget _editorField(
    BuildContext context,
    String label,
    String unit,
    TextEditingController controller,
    bool decimal,
    ValueChanged<String> onChanged,
  ) {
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
                  onChanged: onChanged,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: decimal,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      decimal ? RegExp(r'[0-9.]') : RegExp(r'[0-9]'),
                    ),
                  ],
                  style: GymTypography.display(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: TextStyle(color: colors.muted),
                  ),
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

  static String _weightText(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: _loading
        ? const Center(child: CircularProgressIndicator())
        : _libraryOpen
        ? WorkoutLibraryScreen(
            onBack: () => setState(() => _libraryOpen = false),
            onStart: _loadProgram,
            programs: _programs,
            history: _history,
            onCreate: () => _editProgram(null),
            onEdit: (program) => _editProgram(program),
          )
        : _buildWorkout(context),
  );

  Widget _buildWorkout(BuildContext context) {
    final colors = context.gym;
    final total = _exercises.fold<int>(0, (n, e) => n + e.sets.length);
    final completed = _exercises.fold<int>(
      0,
      (n, e) => n + e.sets.where((s) => s.completed).length,
    );
    final active = _activeSet;
    return ListView(
      key: const Key('workout-screen'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
      children: [
        Row(
          children: [
            _squareButton(
              context,
              Icons.fitness_center,
              () => setState(() => _libraryOpen = true),
              key: const Key('workout-library-launcher'),
              tooltip: 'Open workout library',
              accent: true,
              size: 34,
            ),
            const SizedBox(width: 8),
            Text(
              'WORKOUT',
              style: GymTypography.display(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 180),
                  height: 29,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: .25),
                    ),
                  ),
                  child: TextFormField(
                    key: const Key('workout-name'),
                    controller: _nameController,
                    onChanged: (_) => unawaited(_persist()),
                    maxLength: 24,
                    textAlign: TextAlign.center,
                    style: GymTypography.display(
                      fontSize: 12,
                      color: colors.accent,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      hintText: 'Workout name',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.accent.withValues(alpha: .25)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors.accent.withValues(alpha: .16),
                colors.accent.withValues(alpha: .04),
              ],
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _finished
                              ? 'FINISHED'
                              : _running
                              ? 'LIVE TRAINING'
                              : _elapsedBase + _stopwatch.elapsed.inSeconds > 0
                              ? 'PAUSED'
                              : 'READY TO TRAIN',
                          style: GymTypography.display(
                            fontSize: 10,
                            color: colors.accent,
                            letterSpacing: .8,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _elapsed,
                          key: const Key('workout-timer'),
                          style: GymTypography.display(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$completed/$total sets · $_plannedMinutes min plan',
                          style: GymTypography.body(
                            fontSize: 12,
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  _squareButton(
                    context,
                    _running ? Icons.pause : Icons.play_arrow,
                    () {
                      _setRunning(!_running);
                      unawaited(_persist());
                    },
                    key: const Key('timer-toggle'),
                    tooltip: _running
                        ? 'Pause workout timer'
                        : 'Start workout timer',
                  ),
                  const SizedBox(width: 8),
                  _squareButton(
                    context,
                    Icons.check,
                    _finish,
                    key: const Key('finish-workout'),
                    tooltip: 'Finish workout',
                    filled: true,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: colors.hairline),
              const SizedBox(height: 12),
              Row(
                children: [30, 45, 60, 90]
                    .map(
                      (minutes) => Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: minutes == 90 ? 0 : 7,
                          ),
                          child: _durationChip(context, minutes),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_finished) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: .08),
              border: Border.all(color: colors.accent.withValues(alpha: .25)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Workout complete',
                    style: GymTypography.body(fontSize: 11, color: colors.text),
                  ),
                ),
                InkWell(
                  onTap: _reset,
                  child: Text(
                    'Start over',
                    style: GymTypography.body(
                      fontSize: 11,
                      color: colors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < _exercises.length; i++)
          _exerciseCard(context, i, active),
        OutlinedButton.icon(
          onPressed: _addExercise,
          icon: const Icon(Icons.add),
          label: const Text('ADD EXERCISE'),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              _notice!,
              style: GymTypography.body(color: colors.accent),
            ),
          ),
        const SizedBox(height: 2),
        _actionButton(
          context,
          active == null ? 'ALL SETS COMPLETE' : 'LOG SET ${completed + 1}',
          onTap: active == null || _saving ? null : _logSet,
          filled: true,
          key: const Key('log-set'),
        ),
        const SizedBox(height: 9),
        Text(
          'Draft changes are saved locally. Finish to sync your completed sets.',
          textAlign: TextAlign.center,
          style: GymTypography.body(fontSize: 9, color: colors.muted),
        ),
      ],
    );
  }

  Widget _exerciseCard(BuildContext context, int index, (int, int)? active) {
    final colors = context.gym;
    final exercise = _exercises[index];
    final done = exercise.sets.every((set) => set.completed);
    final isActive = active?.$1 == index;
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
                      TextFormField(
                        key: ValueKey('exercise-name-$index-${exercise.name}'),
                        initialValue: exercise.name,
                        maxLength: 30,
                        readOnly: true,
                        style: GymTypography.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                          letterSpacing: .36,
                        ),
                        decoration: const InputDecoration(
                          counterText: '',
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        exercise.muscles,
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isActive || done
                        ? colors.accent.withValues(alpha: .14)
                        : colors.fill,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isActive || done
                          ? colors.accent.withValues(alpha: .3)
                          : colors.hairline,
                    ),
                  ),
                  child: Text(
                    done
                        ? 'Done'
                        : isActive
                        ? 'Active'
                        : 'Next',
                    style: GymTypography.display(
                      fontSize: 10,
                      color: isActive || done ? colors.accent : colors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.track),
          SizedBox(
            height: 105,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
              children: [
                for (var j = 0; j < exercise.sets.length; j++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _setChip(
                      context,
                      index,
                      j,
                      active?.$1 == index && active?.$2 == j,
                    ),
                  ),
                InkWell(
                  onTap: () => setState(() {
                    exercise.sets.add(
                      exercise.sets.isEmpty
                            ? _LiveSet(0, 10)
                            : exercise.sets.last.copy()
                        ..completed = false,
                    );
                    unawaited(_persist());
                  }),
                  child: Container(
                    width: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.text.withValues(alpha: .12),
                        style: BorderStyle.solid,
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _setChip(
    BuildContext context,
    int exerciseIndex,
    int setIndex,
    bool active,
  ) {
    final colors = context.gym;
    final set = _exercises[exerciseIndex].sets[setIndex];
    final completed = set.completed;
    final foreground = completed
        ? Colors.white
        : active
        ? colors.accent
        : colors.text;
    return InkWell(
      key: Key('set-$exerciseIndex-$setIndex'),
      onTap: () => _editSet(exerciseIndex, setIndex),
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
              completed ? '✓' : 'SET ${setIndex + 1}',
              style: GymTypography.display(
                fontSize: 9,
                color: completed || active ? foreground : colors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${_weightText(set.weight)}kg',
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

  Widget _durationChip(BuildContext context, int minutes) {
    final colors = context.gym;
    final selected = _plannedMinutes == minutes;
    return InkWell(
      key: Key('duration-$minutes'),
      onTap: () {
        setState(() => _plannedMinutes = minutes);
        unawaited(_persist());
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: selected ? colors.accent.withValues(alpha: .14) : colors.fill,
          border: Border.all(
            color: selected
                ? colors.accent.withValues(alpha: .5)
                : colors.hairline,
          ),
        ),
        child: Text(
          '$minutes min',
          style: GymTypography.display(
            fontSize: 12,
            color: selected ? colors.accent : colors.muted,
          ),
        ),
      ),
    );
  }

  Widget _squareButton(
    BuildContext context,
    IconData icon,
    VoidCallback onTap, {
    Key? key,
    required String tooltip,
    bool accent = false,
    bool filled = false,
    double size = 40,
  }) {
    final colors = context.gym;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(filled ? 12 : 11),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: filled
                ? colors.accent
                : accent
                ? colors.accent.withValues(alpha: .1)
                : colors.fill,
            borderRadius: BorderRadius.circular(filled ? 12 : 11),
            border: Border.all(
              color: filled
                  ? colors.accent
                  : accent
                  ? colors.accent.withValues(alpha: .28)
                  : colors.hairline,
            ),
            boxShadow: filled
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: .4),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: accent ? 17 : 20,
            color: filled
                ? Colors.white
                : accent
                ? colors.accent
                : colors.text,
          ),
        ),
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    String text, {
    required VoidCallback? onTap,
    required bool filled,
    Key? key,
  }) {
    final colors = context.gym;
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(filled ? 16 : 14),
      child: Container(
        height: filled ? 52 : 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(filled ? 16 : 14),
          color: onTap == null
              ? colors.fill
              : filled
              ? colors.accent
              : colors.fill,
          border: filled ? null : Border.all(color: colors.hairline),
          boxShadow: onTap != null && filled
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
            color: onTap == null
                ? colors.muted
                : filled
                ? Colors.white
                : colors.accent,
          ),
        ),
      ),
    );
  }
}
