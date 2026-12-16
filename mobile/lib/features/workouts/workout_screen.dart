import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/api/api_client.dart';
import '../../core/sync/workout_sync_service.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_hero_backdrop.dart';
import '../../core/widgets/gym_action_card.dart';
import 'training_programs.dart';
import 'workout_library_screen.dart';
import 'workout_hub_screen.dart';
import 'workout_move_card.dart';
import 'workout_repository.dart';
import 'coach_chat_screen.dart';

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
  const WorkoutScreen({this.isActiveTab = true, super.key});

  final bool isActiveTab;

  @override
  ConsumerState<WorkoutScreen> createState() => WorkoutScreenState();
}

enum _WorkoutView { hub, logger, library }

class WorkoutScreenState extends ConsumerState<WorkoutScreen>
    with WidgetsBindingObserver {
  List<_LiveExercise> _exercises = _initialExercises();
  int _plannedMinutes = 60;
  bool _running = false;
  bool _finished = false;
  _WorkoutView _view = _WorkoutView.hub;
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
  String? _scheduledSessionId;
  String? _editId;
  String _draftId = DateTime.now().microsecondsSinceEpoch.toString();
  String? _notice;
  bool _loading = true;
  bool _saving = false;
  bool? _coachAvailable;
  Future<void> _saveChain = Future<void>.value();
  WorkoutRepository get _repo => ref.read(workoutRepositoryProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(restoreDraft: true);
    unawaited(_refreshCoachStatus());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshCoachStatus());
    }
  }

  Future<void> _refreshAfterSync() async {
    try {
      final pending = await _repo.pending();
      final history = await _repo.workouts();
      if (!mounted) return;
      setState(() {
        _history = history;
        if (pending.isEmpty && _notice == 'Saved locally. Sync pending.') {
          _notice = 'Workout synced.';
        }
      });
    } catch (_) {
      // Keep current screen state if history refresh is unavailable.
    }
  }

  Future<void> _refreshCoachStatus() async {
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return;
      final response = await ref
          .read(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/coach/conversations/status',
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
      if (mounted) {
        setState(() => _coachAvailable = response.data?['available'] == true);
      }
    } catch (_) {
      if (mounted) setState(() => _coachAvailable = false);
    }
  }

  Future<void> _load({bool restoreDraft = false}) async {
    if (restoreDraft) {
      try {
        final drafts = await _repo.drafts();
        if (drafts.isNotEmpty && mounted) {
          _restore(
            drafts.first.payload,
            drafts.first.draftId,
            drafts.first.workoutId,
          );
        }
      } catch (_) {
        /* API data can still load without a local draft. */
      }
    }
    try {
      final templates = await _repo.templates();
      final catalogue = await _repo.exercises();
      final programs = await _repo.programs();
      final history = await _repo.workouts();
      final owned = <TrainingProgram>[];
      const accents = <Color>[
        Color(0xFFFF3D00),
        Color(0xFF00B8D4),
        Color(0xFFA855F7),
        Color(0xFF22C55E),
      ];
      for (final summary in programs) {
        final detail = await _repo.program(summary['id'] as String);
        owned.add(
          TrainingProgram.fromApi(
            Map<String, dynamic>.from(detail['currentVersion'] as Map),
            versionId: detail['currentVersionId'] as String,
            accent: accents[(templates.length + owned.length) % accents.length],
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _programs = [
          for (final (index, template) in templates.indexed)
            TrainingProgram.fromApi(
              template,
              accent: accents[index % accents.length],
            ),
          ...owned,
        ];
        _history = history;
        _loading = false;
        _catalogue = catalogue;
      });
      unawaited(_repo.sync());
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _notice = 'Could not load programs. Retry when connected.';
        });
      }
    }
  }

  void _restore(Map<String, dynamic> data, String id, String? workoutId) {
    setState(() {
      _view = _WorkoutView.logger;
      _draftId = id;
      _editId = workoutId;
      _nameController.text = data['name'] as String? ?? 'Workout';
      _versionId = data['versionId'] as String?;
      _scheduledSessionId = data['scheduledSessionId'] as String?;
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
        'scheduledSessionId': _scheduledSessionId,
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
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'CHOOSE EXERCISE',
                  style: GymTypography.display(
                    fontSize: 18,
                    color: sheetContext.gym.text,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final exercise in _catalogue)
                      ListTile(
                        title: Text(
                          exercise['name'] as String,
                          style: GymTypography.display(
                            fontSize: 15,
                            color: sheetContext.gym.text,
                          ),
                        ),
                        subtitle: Text(
                          exercise['primaryMuscleGroup'] as String,
                          style: GymTypography.display(
                            fontSize: 11,
                            color: sheetContext.gym.muted,
                          ),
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

  Future<void> _editProgram(
    TrainingProgram? existing, {
    bool asNew = false,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProgramEditorSheet(
        existing: existing,
        asNew: asNew,
        catalogue: _catalogue,
        onSave: (body) =>
            _repo.saveProgram(body, id: asNew ? null : existing?.id),
      ),
    );
    if (saved == true && mounted) {
      await _load();
    }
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
                'Use 1â€“500 reps and 0â€“1000 kg with at most two decimals.',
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
          'scheduledSessionId': _scheduledSessionId,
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
      _scheduledSessionId = null;
      _editId = null;
      _draftId = DateTime.now().microsecondsSinceEpoch.toString();
    });
  }

  Future<void> _loadProgram(
    TrainingProgram program, {
    String? scheduledSessionId,
  }) async {
    if (_exercises.isNotEmpty && !_finished) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Replace current draft?',
            style: GymTypography.display(fontSize: 20, color: ctx.gym.text),
          ),
          content: Text(
            'Your current workout draft will be discarded.',
            style: GymTypography.display(fontSize: 14, color: ctx.gym.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Keep draft',
                style: GymTypography.display(fontSize: 13),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Replace',
                style: GymTypography.display(fontSize: 13),
              ),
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
      _scheduledSessionId = scheduledSessionId;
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
      _view = _WorkoutView.logger;
    });
    unawaited(_persist());
  }

  void loadProgram(TrainingProgram program) => _loadProgram(program);
  void loadScheduledProgram(TrainingProgram program, String sessionId) =>
      _loadProgram(program, scheduledSessionId: sessionId);

  /// Called when the Workout tab is selected again from the app shell.
  void showPreferredLanding() {
    if (_loading) return;
    setState(() {
      _view = _exercises.isNotEmpty && !_finished
          ? _WorkoutView.logger
          : _WorkoutView.hub;
    });
  }

  void _reviewProgramProposal(Map<String, dynamic> proposal) {
    final exercises = (proposal['exercises'] as List)
        .cast<Map<String, dynamic>>();
    final program = TrainingProgram(
      id: '',
      name: proposal['name'] as String,
      category: 'AI proposal',
      description: proposal['description'] as String? ?? '',
      moves: exercises
          .map(
            (e) =>
                _catalogue
                    .where((x) => x['id'] == e['exerciseId'])
                    .map((x) => x['name'] as String)
                    .firstOrNull ??
                e['exerciseId'] as String,
          )
          .toList(),
      exerciseIds: exercises.map((e) => e['exerciseId'] as String).toList(),
      targetSets: exercises.map((e) => e['targetSets'] as int).toList(),
      targetReps: exercises.map((e) => e['targetReps'] as int).toList(),
      targetLoads: exercises
          .map((e) => (e['targetLoadKg'] as num?)?.toDouble())
          .toList(),
      accent: const Color(0xFFFF3D00),
    );
    _editProgram(program, asNew: true);
  }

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

  Future<void> _addSet(int exerciseIndex) async {
    final exercise = _exercises[exerciseIndex];
    final previous = exercise.sets.isEmpty ? null : exercise.sets.last;
    final result = await showWorkoutSetEditor(
      context,
      exerciseName: exercise.name,
      setNumber: exercise.sets.length + 1,
      initial: WorkoutSetView(
        reps: previous?.reps ?? 10,
        loadKg: previous?.weight ?? 0,
        completed: false,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      exercise.sets.add(
        _LiveSet(result.loadKg ?? 0, result.reps, completed: result.completed),
      );
    });
    if (result.completed && !_running) _setRunning(true);
    unawaited(_persist());
  }

  Future<void> _editSet(int exerciseIndex, int setIndex) async {
    final exercise = _exercises[exerciseIndex];
    final set = exercise.sets[setIndex];
    final result = await showWorkoutSetEditor(
      context,
      exerciseName: exercise.name,
      setNumber: setIndex + 1,
      initial: WorkoutSetView(
        reps: set.reps,
        loadKg: set.weight,
        completed: set.completed,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      set.weight = result.loadKg ?? 0;
      set.reps = result.reps;
      set.completed = result.completed;
    });
    if (result.completed && !_running) _setRunning(true);
    unawaited(_persist());
  }

  Future<void> _renameWorkout() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameWorkoutDialog(initialName: _nameController.text),
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    setState(() => _nameController.text = name.trim());
    unawaited(_persist());
  }

  Future<void> _openCoach() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CoachChatScreen(onReviewProgram: _reviewProgramProposal),
      ),
    );
    if (mounted) unawaited(_refreshCoachStatus());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      workoutSyncStateProvider.select((state) => state.syncedRevision),
      (previous, next) {
        if (previous != null && next > previous) {
          unawaited(_refreshAfterSync());
        }
      },
    );
    return SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _view == _WorkoutView.library
          ? WorkoutLibraryScreen(
              onBack: () => setState(() => _view = _WorkoutView.hub),
              onStart: _loadProgram,
              programs: _programs,
              history: _history,
              onCreate: () => _editProgram(null),
              onEdit: (program) => _editProgram(program),
            )
          : _view == _WorkoutView.hub
          ? WorkoutHubScreen(
              hasDraft: _exercises.isNotEmpty && !_finished,
              isVisible: widget.isActiveTab,
              onLogWorkout: () => setState(() => _view = _WorkoutView.logger),
              onCreateProgram: () => _editProgram(null),
              onBrowseWorkouts: () =>
                  setState(() => _view = _WorkoutView.library),
              onOpenCoach: _openCoach,
            )
          : Stack(
              children: [
                const Positioned.fill(
                  child: GymHeroBackdrop(showAccentGlow: true),
                ),
                _buildWorkout(context),
                Positioned(
                  right: 19,
                  bottom: 10,
                  child: _coachLauncher(context),
                ),
              ],
            ),
    );
  }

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
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 112),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  IconButton(
                    key: const Key('workout-back-to-hub'),
                    tooltip: 'Back to workout choices',
                    onPressed: () => setState(() => _view = _WorkoutView.hub),
                    icon: Icon(Icons.arrow_back_rounded, color: colors.text),
                  ),
                  Text(
                    'WORKOUT',
                    style: GymTypography.display(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('workout-library-launcher'),
                    onPressed: () =>
                        setState(() => _view = _WorkoutView.library),
                    icon: const Icon(Icons.fitness_center, size: 17),
                    label: Text(
                      'SEE WORKOUTS',
                      style: GymTypography.display(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .5,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              if (_exercises.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'CURRENT WORKOUT  ',
                            style: GymTypography.display(
                              fontSize: 10,
                              color: colors.muted,
                              letterSpacing: .6,
                            ),
                          ),
                          Text(
                            _nameController.text,
                            key: const Key('workout-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.display(
                              fontSize: 13,
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Rename workout',
                      onPressed: _renameWorkout,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: .25),
                  ),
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
                                    : _elapsedBase +
                                              _stopwatch.elapsed.inSeconds >
                                          0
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
                                '$completed/$total sets Â· $_plannedMinutes min plan',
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: .08),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: .25),
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Workout complete',
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.text,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: _reset,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              'Start over',
                              style: GymTypography.body(
                                fontSize: 11,
                                color: colors.accent,
                              ),
                            ),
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
              GymActionCard(
                title: 'ADD EXERCISE',
                subtitle: 'Choose from the exercise library',
                icon: Icons.add,
                onTap: _addExercise,
              ),
              const SizedBox(height: 12),
              if (_notice != null)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    _notice!,
                    style: GymTypography.body(color: colors.accent),
                  ),
                ),
              const SizedBox(height: 2),
            ],
          ),
        ),
        _actionButton(
          context,
          active == null ? 'ALL SETS COMPLETE' : 'LOG SET ${completed + 1}',
          onTap: active == null || _saving ? null : _logSet,
          filled: true,
          key: const Key('log-set'),
        ),
        const SizedBox(height: 9),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Draft changes are saved locally. Finish to sync your completed sets.',
            textAlign: TextAlign.center,
            style: GymTypography.body(fontSize: 9, color: colors.muted),
          ),
        ),
      ],
    );
  }

  Widget _exerciseCard(BuildContext context, int index, (int, int)? active) {
    final exercise = _exercises[index];
    final done =
        exercise.sets.isNotEmpty && exercise.sets.every((set) => set.completed);
    return WorkoutMoveCard(
      name: exercise.name,
      subtitle: exercise.muscles,
      status: done
          ? 'Done'
          : active?.$1 == index
          ? 'Active'
          : 'Next',
      sets: [
        for (final set in exercise.sets)
          WorkoutSetView(
            reps: set.reps,
            loadKg: set.weight,
            completed: set.completed,
          ),
      ],
      activeSetIndex: active?.$1 == index ? active?.$2 : null,
      setKeyPrefix: 'set-$index',
      onSetTap: (setIndex) => _editSet(index, setIndex),
      onAddSet: () => _addSet(index),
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
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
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
          textAlign: TextAlign.center,
          style: GymTypography.display(
            fontSize: 12,
            color: selected ? colors.accent : colors.muted,
          ),
        ),
      ),
    );
  }

  Widget _coachLauncher(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Open workout coach',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            label: 'Open workout coach chat',
            child: InkWell(
              key: const Key('workout-coach-launcher'),
              onTap: _openCoach,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: colors.accent,
                  border: Border.all(
                    color: colors.accent.withValues(alpha: .5),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: .34),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  size: 23,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          if (_coachAvailable != null)
            Positioned(
              top: -5,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                decoration: BoxDecoration(
                  color: _coachAvailable!
                      ? (dark ? colors.accent : colors.green)
                      : colors.muted,
                  border: Border.all(color: colors.background, width: 2),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  _coachAvailable! ? 'ONLINE' : 'OFFLINE',
                  style: GymTypography.display(
                    fontSize: 7,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: .35,
                  ),
                ),
              ),
            ),
        ],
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
    double size = 48,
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
        constraints: BoxConstraints(minHeight: filled ? 52 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
          textAlign: TextAlign.center,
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

class _RenameWorkoutDialog extends StatefulWidget {
  const _RenameWorkoutDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameWorkoutDialog> createState() => _RenameWorkoutDialogState();
}

class _RenameWorkoutDialogState extends State<_RenameWorkoutDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return AlertDialog(
      scrollable: true,
      title: Text(
        'Rename workout',
        style: GymTypography.display(fontSize: 20, color: colors.text),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 24,
        textCapitalization: TextCapitalization.words,
        style: GymTypography.display(fontSize: 15, color: colors.text),
        decoration: InputDecoration(
          labelText: 'Workout name',
          labelStyle: GymTypography.display(fontSize: 13, color: colors.muted),
        ),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: GymTypography.display(fontSize: 13)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text('Save', style: GymTypography.display(fontSize: 13)),
        ),
      ],
    );
  }
}

class _ProgramEditorSheet extends StatefulWidget {
  const _ProgramEditorSheet({
    required this.existing,
    required this.asNew,
    required this.catalogue,
    required this.onSave,
  });

  final TrainingProgram? existing;
  final bool asNew;
  final List<Map<String, dynamic>> catalogue;
  final Future<void> Function(Map<String, Object?> body) onSave;

  @override
  State<_ProgramEditorSheet> createState() => _ProgramEditorSheetState();
}

class _ProgramEditorSheetState extends State<_ProgramEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final List<Map<String, Object?>> _exercises;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? '');
    _description = TextEditingController(text: existing?.description ?? '');
    _exercises = <Map<String, Object?>>[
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
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  String _exerciseName(Object? exerciseId) {
    return widget.catalogue
            .where((exercise) => exercise['id'] == exerciseId)
            .map((exercise) => exercise['name'] as String)
            .firstOrNull ??
        exerciseId.toString();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty || _exercises.isEmpty) {
      setState(() => _error = 'A program needs a name and exercise.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave({
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'exercises': _exercises,
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save program.';
        });
      }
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
            18,
            18,
            18,
            MediaQuery.viewInsetsOf(context).bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.existing == null || widget.asNew
                      ? 'CREATE PROGRAM'
                      : 'EDIT PROGRAM',
                  style: GymTypography.display(
                    fontSize: 22,
                    color: colors.text,
                  ),
                ),
                TextField(
                  controller: _name,
                  enabled: !_saving,
                  style: GymTypography.display(
                    fontSize: 15,
                    color: colors.text,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Name',
                    labelStyle: GymTypography.display(
                      fontSize: 13,
                      color: colors.muted,
                    ),
                  ),
                ),
                TextField(
                  controller: _description,
                  enabled: !_saving,
                  style: GymTypography.display(
                    fontSize: 15,
                    color: colors.text,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Description',
                    labelStyle: GymTypography.display(
                      fontSize: 13,
                      color: colors.muted,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                for (final item in _exercises)
                  WorkoutMoveCard(
                    name: _exerciseName(item['exerciseId']),
                    subtitle: 'PROGRAM EXERCISE',
                    status: 'Plan',
                    sets: [
                      for (
                        var setIndex = 0;
                        setIndex < (item['targetSets'] as int);
                        setIndex++
                      )
                        WorkoutSetView(
                          reps: item['targetReps'] as int,
                          loadKg: (item['targetLoadKg'] as num?)?.toDouble(),
                        ),
                    ],
                    setKeyPrefix: 'program-${item['exerciseId']}',
                    onSetTap: (setIndex) async {
                      if (_saving) return;
                      final result = await showWorkoutSetEditor(
                        context,
                        exerciseName: _exerciseName(item['exerciseId']),
                        setNumber: setIndex + 1,
                        initial: WorkoutSetView(
                          reps: item['targetReps'] as int,
                          loadKg: (item['targetLoadKg'] as num?)?.toDouble(),
                        ),
                        allowCompletion: false,
                      );
                      if (result != null && mounted) {
                        setState(() {
                          item['targetReps'] = result.reps;
                          item['targetLoadKg'] = result.loadKg;
                        });
                      }
                    },
                    onAddSet: () {
                      if (!_saving && (item['targetSets'] as int) < 50) {
                        setState(
                          () => item['targetSets'] =
                              (item['targetSets'] as int) + 1,
                        );
                      }
                    },
                    onRemoveSet: () {
                      if (!_saving && (item['targetSets'] as int) > 1) {
                        setState(
                          () => item['targetSets'] =
                              (item['targetSets'] as int) - 1,
                        );
                      }
                    },
                    onRemove: () {
                      if (!_saving) {
                        setState(() => _exercises.remove(item));
                      }
                    },
                  ),
                GymActionCard(
                  title: 'ADD EXERCISE',
                  subtitle: 'Choose from the exercise library',
                  icon: Icons.add,
                  onTap: () async {
                    if (_saving) return;
                    final picked = await showDialog<Map<String, dynamic>>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(
                          'Choose exercise',
                          style: GymTypography.display(
                            fontSize: 20,
                            color: ctx.gym.text,
                          ),
                        ),
                        content: SizedBox(
                          width: 300,
                          height: 320,
                          child: ListView(
                            children: [
                              for (final exercise in widget.catalogue)
                                ListTile(
                                  title: Text(
                                    exercise['name'] as String,
                                    style: GymTypography.display(
                                      fontSize: 15,
                                      color: ctx.gym.text,
                                    ),
                                  ),
                                  onTap: () => Navigator.pop(ctx, exercise),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                    if (picked != null && mounted) {
                      setState(
                        () => _exercises.add({
                          'exerciseId': picked['id'],
                          'targetSets': 3,
                          'targetReps': 10,
                          'targetLoadKg': null,
                          'restSeconds': null,
                        }),
                      );
                    }
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: GymTypography.body(color: colors.accent),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    'SAVE PROGRAM',
                    style: GymTypography.display(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
