import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sync/workout_sync_service.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../coach/data/coach_repository.dart';
import '../../../coach/presentation/screens/coach_hub_screen.dart';
import '../../../profile/presentation/unit_preference.dart';
import '../../domain/training_programs.dart';
import '../controllers/workout_library_controller.dart';
import '../controllers/workout_providers.dart';
import '../controllers/workout_session_controller.dart';
import 'live_workout_screen.dart';
import 'manual_workout_screen.dart';
import 'program_publication_screen.dart';
import 'program_editor_screen.dart';
import 'shared_programs_screen.dart';
import 'workout_hub_screen.dart';
import 'workout_library_screen.dart';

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
  _WorkoutView _view = _WorkoutView.hub;
  _WorkoutView _libraryReturnView = _WorkoutView.hub;
  int _libraryRevision = 0;
  int _recordHistoryRevision = 0;
  bool _keepHubOnDraftRestore = false;
  bool _startingProgram = false;
  bool? _coachAvailable;
  late final WorkoutLibraryController _library;
  late final WorkoutSessionController _session;
  late final Future<void> _initialLoad;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _library = WorkoutLibraryController(
      ref.read(workoutLibraryRepositoryProvider),
    );
    _session = WorkoutSessionController(
      ref.read(workoutSessionRepositoryProvider),
    );
    _initialLoad = _load(restoreDraft: true);
    unawaited(_refreshCoachStatus());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshCoachStatus());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    super.dispose();
  }

  Future<void> _refreshAfterSync() async {
    final revision = ++_recordHistoryRevision;
    try {
      final pending = await _session.hasPendingWrites();
      await _library.refreshHistory();
      if (!mounted || revision != _recordHistoryRevision) return;
      setState(() {
        _session.useHistory(pending ? null : _library.history);
        if (!pending) _session.markSynced();
      });
    } catch (_) {
      // Keep the browsable history, but don't use an unverified baseline for PRs.
      if (mounted && revision == _recordHistoryRevision) {
        setState(() => _session.useHistory(null));
      }
    }
  }

  Future<void> _refreshCoachStatus() async {
    try {
      final status = await ref.read(coachRepositoryProvider).getStatus();
      if (mounted) setState(() => _coachAvailable = status.available);
    } catch (_) {
      if (mounted) setState(() => _coachAvailable = false);
    }
  }

  Future<void> _load({bool restoreDraft = false}) async {
    final revision = ++_recordHistoryRevision;
    if (restoreDraft) {
      try {
        final restored = await _session.restore();
        if (restored && mounted && !_keepHubOnDraftRestore) {
          setState(() => _view = _WorkoutView.logger);
        }
      } catch (_) {
        // Library data can still load without a local draft.
      }
    }
    if (!mounted) return;
    try {
      await _library.load();
      if (!mounted) return;
      _session.applyRestPrescription(_library.programs);
      // Remote history is incomplete while local writes await sync. A missing
      // queue status must not break library access or mislabel a record.
      try {
        final pending = await _session.hasPendingWrites();
        if (mounted && revision == _recordHistoryRevision) {
          _session.useHistory(pending ? null : _library.history);
        }
      } catch (_) {
        if (mounted && revision == _recordHistoryRevision) {
          _session.useHistory(null);
        }
      }
      if (mounted) unawaited(_session.sync());
    } catch (_) {
      if (mounted) {
        _session.notice = 'Could not load programs. Retry when connected.';
      }
    }
    if (mounted) setState(() {});
  }

  Future<WorkoutFinishResult> _finish() async {
    final result = await _session.finish();
    // Even a local-only save can establish a higher weight. A subsequent
    // session must not award another PR against the pre-save server history.
    if (mounted && _session.finished) {
      final revision = ++_recordHistoryRevision;
      _session.useHistory(null);
      if (result == WorkoutFinishResult.saved) {
        unawaited(_refreshAfterFinish(revision));
      }
    }
    return result;
  }

  Future<void> _refreshAfterFinish(int revision) async {
    try {
      await _library.refreshHistory();
      if (mounted && revision == _recordHistoryRevision) {
        setState(() => _session.useHistory(_library.history));
      }
    } catch (_) {
      // Saving succeeded. Keep the baseline unknown; never delay the summary.
    }
  }

  void _reviewProgramProposal(Map<String, dynamic> proposal) {
    _editProgram(_library.reviewProposal(proposal), asNew: true);
  }

  Future<bool> _editProgram(
    TrainingProgram? existing, {
    bool asNew = false,
    bool openLibraryOnSave = true,
    String? templateId,
  }) async {
    TrainingProgram? savedProgram;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProgramEditorScreen(
          imperial: ref.read(useImperialUnitsProvider),
          existing: existing,
          ownerName: existing == null
              ? widget.accountDisplayName?.call()
              : null,
          asNew: asNew,
          templateId: templateId,
          catalogue: _library.catalogue,
          onSave: (body) async {
            savedProgram = await _library.saveProgram(
              body,
              id: asNew ? null : existing?.id,
            );
          },
        ),
      ),
    );
    if (saved == true && mounted) {
      if (savedProgram case final program?) {
        setState(() => _library.showSavedProgram(program));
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

  Future<void> _logCompletedWorkout() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ManualWorkoutScreen(catalogue: _library.catalogue),
      ),
    );
    if (saved != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Workout logged.')));
    unawaited(_refreshAfterSync());
  }

  /// Opens the editor prefilled from a library template and saves the result
  /// as a new owned program; the template itself is never modified.
  void _saveTemplateAsProgram(TrainingProgram template) {
    unawaited(_editProgram(template, asNew: true, templateId: template.id));
  }

  void _sharePublicly(TrainingProgram program) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProgramPublicationScreen(
            repository: ref.read(sharedProgramRepositoryProvider),
            programId: program.id,
            customExerciseIds: {
              for (final exercise in _library.catalogue)
                if (exercise['isCustom'] == true) exercise['id'] as String,
            },
            imperial: ref.read(useImperialUnitsProvider),
          ),
        ),
      ),
    );
  }

  Future<void> _browsePublicPlans() async {
    final importedId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => SharedProgramsScreen(
          repository: ref.read(sharedProgramRepositoryProvider),
          ownProgramIds: {
            for (final program in _library.programs)
              if (program.versionId != null) program.id,
          },
          imperial: ref.read(useImperialUnitsProvider),
        ),
      ),
    );
    if (importedId == null || !mounted) return;
    _openLibrary(resetToMyPrograms: true);
    await _load();
    if (!mounted) return;
    final shown = _library.programs.any((program) => program.id == importedId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          shown
              ? 'Plan imported to My Programs.'
              : 'Plan imported. It will appear in My Programs when your '
                    'library reloads.',
        ),
      ),
    );
  }

  Future<void> _loadProgram(
    TrainingProgram program, {
    String? scheduledSessionId,
  }) async {
    if (_startingProgram || _session.saving || _session.changingDraft) return;
    _startingProgram = true;
    final hadDraft = _session.hasDraft;
    try {
      if (hadDraft) {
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
      }
      final started = await _session.startProgram(
        program,
        scheduledSessionId: scheduledSessionId,
        replaceDraft: hadDraft,
      );
      if (!mounted) return;
      if (started) {
        setState(() => _view = _WorkoutView.logger);
      } else if (_session.notice case final notice?) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(notice)));
      }
    } finally {
      _startingProgram = false;
    }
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
    if (_library.loading) return;
    setState(() {
      _view = _session.hasDraft ? _WorkoutView.logger : _WorkoutView.hub;
    });
  }

  /// Opens the existing new-program editor directly. Returns true when saved.
  Future<bool> openCreateProgramEditor() async {
    if (_library.loading) {
      await _initialLoad;
    } else if (_library.catalogue.isEmpty) {
      await _load();
    }
    if (!mounted) return false;
    setState(() {
      _view = _session.hasDraft ? _WorkoutView.logger : _WorkoutView.hub;
    });
    return _editProgram(null, openLibraryOnSave: false);
  }

  /// Exercise catalogue loaded for workouts and shared with the AI Coach tab.
  Future<List<Map<String, dynamic>>> coachCatalogue() async {
    await _initialLoad;
    return _library.catalogue;
  }

  /// Opens the existing program-proposal review flow from the AI Coach tab.
  void reviewCoachProgram(Map<String, dynamic> proposal) =>
      _reviewProgramProposal(proposal);

  /// Refreshes local workout/program data after the AI Coach saves changes.
  void refreshFromCoach({bool reloadLibrary = false}) {
    if (reloadLibrary) {
      unawaited(_load());
    }
    unawaited(_refreshAfterSync());
  }

  /// Registers a custom exercise created via the AI Coach tab.
  void addCustomExercise(Map<String, dynamic> exercise) {
    if (!mounted) return;
    setState(() => _library.addExercise(exercise));
  }

  Future<void> _openCoach() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CoachHubScreen(
          onReviewProgram: _reviewProgramProposal,
          onProgramSaved: () => unawaited(_load()),
          onStartSuggestedWorkout: loadProgram,
          catalogue: _library.catalogue,
          onWorkoutSaved: () {
            unawaited(_refreshAfterSync());
          },
          onCustomExerciseCreated: (exercise) {
            if (mounted) {
              setState(() => _library.addExercise(exercise));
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
      child: _library.loading
          ? const Center(child: CircularProgressIndicator())
          : _view == _WorkoutView.library
          ? WorkoutLibraryScreen(
              key: ValueKey(_libraryRevision),
              imperial: ref.watch(useImperialUnitsProvider),
              onBack: () => setState(() => _view = _libraryReturnView),
              onStart: _loadProgram,
              programs: _library.programs,
              catalogue: _library.catalogue,
              history: _library.history,
              onCreate: () => _editProgram(null),
              onEdit: (program) => _editProgram(program),
              onSaveAsProgram: _saveTemplateAsProgram,
              onSharePublicly: _sharePublicly,
              onBrowsePublicPlans: _browsePublicPlans,
            )
          : _view == _WorkoutView.hub
          ? WorkoutHubScreen(
              hasDraft: _session.hasDraft,
              isVisible: widget.isActiveTab,
              onLogWorkout: () => setState(() => _view = _WorkoutView.logger),
              onCreateProgram: () => _editProgram(null),
              onBrowseWorkouts: _openLibrary,
              onOpenCoach: _openCoach,
              onLogCompletedWorkout: _logCompletedWorkout,
            )
          : LiveWorkoutScreen(
              session: _session,
              catalogue: _library.catalogue,
              coachAvailable: _coachAvailable,
              onBack: () => setState(() => _view = _WorkoutView.hub),
              onOpenLibrary: _openLibrary,
              onOpenCoach: _openCoach,
              onFinish: _finish,
            ),
    );
  }
}
