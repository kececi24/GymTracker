import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/api/api_client.dart';
import '../../core/sync/workout_sync_service.dart';
import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_hero_backdrop.dart';
import '../../core/widgets/gym_action_card.dart';
import '../../core/widgets/gym_mode_switch.dart';
import 'exercise_picker.dart';
import 'program_editor_screen.dart';
import 'training_programs.dart';
import 'workout_library_screen.dart';
import 'workout_hub_screen.dart';
import 'workout_move_card.dart';
import 'workout_repository.dart';
import '../coach/presentation/screens/coach_hub_screen.dart';
import '../profile/domain/weight_formatters.dart';
import '../profile/presentation/unit_preference.dart';

class _LiveSet {
  _LiveSet(this.weight, this.reps, {this.completed = false});
  double? weight;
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
  const WorkoutScreen({
    this.isActiveTab = true,
    this.accountDisplayName,
    super.key,
  });

  final bool isActiveTab;
  final String? Function()? accountDisplayName;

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
  _WorkoutView _libraryReturnView = _WorkoutView.hub;
  int _libraryRevision = 0;
  bool _keepHubOnDraftRestore = false;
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
  Future<void>? _initialLoad;
  WorkoutRepository get _repo => ref.read(workoutRepositoryProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialLoad = _load(restoreDraft: true);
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
      final response = await ref
          .read(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/coach/conversations/status',
            options: await _repo.authOptions(),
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
          TrainingProgram.fromOwnedApi(
            detail,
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
      if (!_keepHubOnDraftRestore) _view = _WorkoutView.logger;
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
                  ((s as Map)['weight'] as num?)?.toDouble(),
                  s['reps'] as int,
                  completed: s['completed'] as bool,
                ),
              )
              .toList(),
        );
      }).toList();
    });
  }

  Future<void> _persist({bool removeEmptyDraft = false}) {
    _saveChain = _saveChain.then(
      (_) => _writeDraft(removeEmptyDraft: removeEmptyDraft),
    );
    return _saveChain;
  }

  Future<void> _writeDraft({bool removeEmptyDraft = false}) async {
    try {
      if (_exercises.isEmpty) {
        if (removeEmptyDraft) await _repo.deleteDraft(_draftId);
        return;
      }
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
    final picked = await pickCatalogueExercise(context, _catalogue);
    if (picked == null || !mounted) return;
    setState(
      () => _exercises.add(
        _LiveExercise(
          picked['id'] as String,
          picked['name'] as String,
          (picked['primaryTarget'] as Map?)?['label'] as String? ??
              picked['primaryMuscleGroup'] as String,
          [_LiveSet(defaultExerciseLoadKg(picked['category'] as String?), 10)],
        ),
      ),
    );
    unawaited(_persist());
  }

  Future<bool> _editProgram(
    TrainingProgram? existing, {
    bool asNew = false,
    bool openLibraryOnSave = true,
  }) async {
    Map<String, dynamic>? savedDetails;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProgramEditorScreen(
          imperial: ref.read(useImperialUnitsProvider),
          existing: existing,
          ownerName: existing == null
              ? widget.accountDisplayName?.call()
              : null,
          asNew: asNew,
          catalogue: _catalogue,
          onSave: (body) async {
            savedDetails = await _repo.saveProgram(
              body,
              id: asNew ? null : existing?.id,
            );
          },
        ),
      ),
    );
    if (saved == true && mounted) {
      if (savedDetails case final detail?
          when detail['currentVersion'] is Map &&
              detail['currentVersionId'] is String) {
        final program = TrainingProgram.fromOwnedApi(detail);
        setState(() {
          _programs = [
            program,
            ..._programs.where((previous) => previous.id != program.id),
          ];
        });
      }
      if (existing == null && openLibraryOnSave) {
        _openLibrary(resetToMyPrograms: true);
      }
      if (asNew) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Program saved to your library.')),
        );
      }
      await _load();
      return true;
    }
    return false;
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
    if (_saving || _finished) return;
    final sets = <Map<String, Object?>>[];
    for (final exercise in _exercises) {
      for (final set in exercise.sets.where((set) => set.completed)) {
        final load = set.weight;
        if (set.reps < 1 ||
            set.reps > 500 ||
            (load != null &&
                (!load.isFinite ||
                    load < 0 ||
                    load > 1000 ||
                    roundWeightToStoragePrecision(load) != load))) {
          final limit = weightLimitLabel(
            1000,
            imperial: ref.read(useImperialUnitsProvider),
          );
          setState(
            () => _notice =
                'Use 1–500 reps and 0–$limit with at most two decimals.',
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
    setState(() => _saving = true);
    try {
      await _persist();
      if (!mounted) return;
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
      if (replace != true || !mounted) return;
      await _saveChain;
      if (!mounted) return;
      await _repo.deleteDraft(_draftId);
      if (!mounted) return;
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
      _editId = null;
      _draftId = DateTime.now().microsecondsSinceEpoch.toString();
      _exercises = [
        for (var i = 0; i < program.moves.length; i++)
          _LiveExercise(
            program.exerciseIds[i],
            program.moves[i],
            'Program exercise',
            List.generate(
              program.targetSets[i],
              (_) => _LiveSet(program.targetLoads[i], program.targetReps[i]),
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

  void showHub() {
    _keepHubOnDraftRestore = true;
    if (_view != _WorkoutView.hub) {
      setState(() => _view = _WorkoutView.hub);
    }
  }

  void _openLibrary({bool resetToMyPrograms = false}) {
    if (_view == _WorkoutView.library && !resetToMyPrograms) return;
    setState(() {
      if (_view != _WorkoutView.library) _libraryReturnView = _view;
      _view = _WorkoutView.library;
      if (resetToMyPrograms) _libraryRevision++;
    });
  }

  /// Opens an active draft from a workout shortcut when one is available.
  void showPreferredLanding() {
    if (_loading) return;
    setState(() {
      _view = _exercises.isNotEmpty && !_finished
          ? _WorkoutView.logger
          : _WorkoutView.hub;
    });
  }

  /// Opens the existing new-program editor directly. Returns true when saved.
  Future<bool> openCreateProgramEditor() async {
    if (_loading && _initialLoad != null) {
      await _initialLoad;
    } else if (_catalogue.isEmpty) {
      await _load();
    }
    if (!mounted) return false;
    setState(() {
      _view = _exercises.isNotEmpty && !_finished
          ? _WorkoutView.logger
          : _WorkoutView.hub;
    });
    return _editProgram(null, openLibraryOnSave: false);
  }

  void _reviewProgramProposal(Map<String, dynamic> proposal) {
    final names = {for (final item in _catalogue) item['id']: item['name']};
    final program = TrainingProgram.fromApi({
      ...proposal,
      'exercises': [
        for (final item
            in (proposal['exercises'] as List).cast<Map<String, dynamic>>())
          {...item, 'exerciseName': names[item['exerciseId']]},
      ],
    });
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
      imperial: ref.read(useImperialUnitsProvider),
      exerciseName: exercise.name,
      setNumber: exercise.sets.length + 1,
      initial: WorkoutSetView(
        reps: previous?.reps ?? 10,
        loadKg: previous == null ? 0 : previous.weight,
        completed: false,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      exercise.sets.add(
        _LiveSet(result.loadKg, result.reps, completed: result.completed),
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
      imperial: ref.read(useImperialUnitsProvider),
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
      set.weight = result.loadKg;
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
        builder: (_) => CoachHubScreen(
          onReviewProgram: _reviewProgramProposal,
          catalogue: _catalogue,
          onWorkoutSaved: () {
            unawaited(_refreshAfterSync());
          },
          onCustomExerciseCreated: (exercise) {
            if (mounted) {
              setState(() => _catalogue = [..._catalogue, exercise]);
            }
          },
        ),
      ),
    );
    if (mounted) {
      unawaited(_refreshCoachStatus());
      unawaited(_refreshAfterSync());
    }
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
      bottom: _view != _WorkoutView.hub,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _view == _WorkoutView.library
          ? WorkoutLibraryScreen(
              key: ValueKey(_libraryRevision),
              imperial: ref.watch(useImperialUnitsProvider),
              onBack: () => setState(() => _view = _libraryReturnView),
              onStart: _loadProgram,
              programs: _programs,
              catalogue: _catalogue,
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
              onBrowseWorkouts: _openLibrary,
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
              Row(
                children: [
                  IconButton(
                    key: const Key('workout-back-to-hub'),
                    tooltip: 'Back to workout choices',
                    onPressed: () => setState(() => _view = _WorkoutView.hub),
                    icon: Icon(Icons.arrow_back_rounded, color: colors.text),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LIVE WORKOUT',
                      style: GymTypography.display(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('workout-library-launcher'),
                    onPressed: _openLibrary,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: colors.card,
                      foregroundColor: colors.text,
                      side: BorderSide(color: colors.hairline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      Icons.fitness_center,
                      size: 17,
                      color: colors.accent,
                    ),
                    label: Text(
                      'Library',
                      style: GymTypography.display(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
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
                                '$completed/$total sets | $_plannedMinutes min plan',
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
    final canRemove = !_saving && !_finished;
    final lastUnlogged = exercise.sets
        .where((set) => !set.completed)
        .lastOrNull;
    final done =
        exercise.sets.isNotEmpty && exercise.sets.every((set) => set.completed);
    return WorkoutMoveCard(
      imperial: ref.watch(useImperialUnitsProvider),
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
      onRemoveSet: canRemove && exercise.sets.length > 1 && lastUnlogged != null
          ? () {
              if (_saving || _finished || exercise.sets.length <= 1) return;
              setState(() => exercise.sets.remove(lastUnlogged));
              unawaited(_persist());
            }
          : null,
      onRemove: canRemove
          ? () {
              if (_saving || _finished) return;
              setState(() => _exercises.remove(exercise));
              unawaited(_persist(removeEmptyDraft: true));
            }
          : null,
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
                child: Center(
                  child: SvgPicture.asset(
                    'assets/images/Happy_biceps.svg',
                    width: 23,
                    height: 23,
                    excludeFromSemantics: true,
                  ),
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
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.hairline),
    );
    return Dialog(
      alignment: Alignment.center,
      constraints: const BoxConstraints(maxWidth: 420),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rename workout',
                    style: GymTypography.display(
                      fontSize: 22,
                      color: colors.text,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              style: GymTypography.display(fontSize: 15, color: colors.text),
              decoration: InputDecoration(
                labelText: 'Workout name',
                filled: true,
                fillColor: colors.card,
                border: fieldBorder,
                enabledBorder: fieldBorder,
              ),
              onSubmitted: (value) => Navigator.pop(context, value),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(context, _controller.text),
              style: FilledButton.styleFrom(
                backgroundColor: GymModeSwitch.selectedFill(context),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
              ),
              child: Text('Save', style: GymTypography.display(fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}
