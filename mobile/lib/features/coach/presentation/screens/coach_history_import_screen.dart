import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/presentation/widgets/goals_preferences_fields.dart';
import '../../application/coach_models.dart';
import '../../data/coach_history_import_store.dart';
import '../../data/coach_repository.dart';
import '../widgets/coach_action_dialog.dart';
import 'coach_draft_review_screen.dart';

class CoachHistoryImportScreen extends ConsumerStatefulWidget {
  const CoachHistoryImportScreen({
    required this.owner,
    required this.catalogue,
    required this.onReceipt,
    this.onWorkoutSaved,
    super.key,
  });

  final String owner;
  final List<Map<String, dynamic>> catalogue;
  final ValueChanged<CoachWorkoutReceipt> onReceipt;
  final VoidCallback? onWorkoutSaved;

  @override
  ConsumerState<CoachHistoryImportScreen> createState() =>
      _CoachHistoryImportScreenState();
}

class _CoachHistoryImportScreenState
    extends ConsumerState<CoachHistoryImportScreen> {
  final _note = TextEditingController();
  List<CoachHistoryWorkout> _workouts = [];
  bool _loading = true;
  bool _importing = false;
  bool _showInput = false;
  String? _error;

  CoachHistoryImportStore get _store =>
      ref.read(coachHistoryImportStoreProvider);

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadDrafts() async {
    try {
      final workouts = await _store.read(widget.owner);
      if (!mounted) return;
      setState(() {
        _workouts = workouts;
        _showInput = workouts.isEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your workout drafts.';
        _loading = false;
      });
    }
  }

  Future<void> _import() async {
    final text = _note.text.trim();
    if (_importing || text.isEmpty) return;
    final repository = ref.read(coachRepositoryProvider);
    final store = _store;
    final owner = widget.owner;
    if (repository.currentOwnerUid != owner) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final proposals = await repository.importWorkoutHistory(text);
      if (repository.currentOwnerUid != owner) return;
      await store.add(owner, [
        for (final proposal in proposals)
          CoachHistoryWorkout.fromDraft(proposal.name, proposal.draft),
      ]);
      if (!mounted) return;
      _note.clear();
      await _loadDrafts();
    } on CoachApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not prepare your workout drafts. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _review(CoachHistoryWorkout workout) async {
    final store = _store;
    final owner = widget.owner;
    final repository = ref.read(coachRepositoryProvider);
    if (repository.currentOwnerUid != owner) return;
    final session = workout.session;
    final result = await Navigator.of(context).push<CoachDraftReviewResult>(
      MaterialPageRoute<CoachDraftReviewResult>(
        builder: (_) => CoachDraftReviewScreen(
          draft: session.draft,
          catalogue: widget.catalogue,
          operationId: session.operationId,
          historyDraftId: workout.draftId,
          historyOwner: owner,
          reviewEdits: session.reviewEdits,
          onDraftEdited: (edits) async {
            if (repository.currentOwnerUid != owner) {
              throw StateError('The workout belongs to a different account.');
            }
            await store.add(owner, [
              CoachHistoryWorkout(
                workout.name,
                session.copyWith(reviewEdits: edits),
              ),
            ]);
          },
          onWorkoutSaved: widget.onWorkoutSaved,
        ),
      ),
    );
    if (!mounted || repository.currentOwnerUid != owner) return;
    setState(() => _error = null);
    final receipt = result?.receipt;
    if (receipt != null) {
      widget.onReceipt(receipt);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: context.gym.card,
          padding: EdgeInsets.zero,
          content: const PreferencesStatusBanner(
            message: 'Your workout changed.',
            isError: false,
          ),
        ),
      );
    } else if (result != null) {
      try {
        await store.remove(owner, workout.draftId);
      } catch (_) {
        if (mounted) {
          setState(() => _error = 'Could not discard this workout draft.');
        }
      }
    }
    if (mounted) await _loadDrafts();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return PopScope(
      canPop: !_importing,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(title: const Text('Import workout history')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (_loading)
                Center(child: CircularProgressIndicator(color: colors.accent))
              else ...[
                if (_showInput) ...[
                  const Text(
                    'Enter up to 7 workouts. Start each workout with a date, then list the exercises, sets, reps, and weights.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('coach-history-import-note'),
                    controller: _note,
                    enabled: !_importing,
                    onChanged: (_) => setState(() {}),
                    minLines: 5,
                    maxLines: 10,
                    maxLength: 2000,
                    decoration: InputDecoration(
                      labelText: 'Workout notes',
                      alignLabelWithHint: true,
                      hintText: '20.12.2026\nBiceps curls, 3 sets of 12 at 12 kg\n21.12.2026\nBench press, 3 sets of 12 at 100 kg',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  FilledButton(
                    key: const Key('coach-history-import-prepare'),
                    onPressed: _importing || _note.text.trim().isEmpty
                        ? null
                        : _import,
                    style: CoachActionDialog.primaryButtonStyle(context),
                    child: _importing
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Prepare workouts'),
                  ),
                ] else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _showInput = true),
                      icon: const Icon(Icons.add),
                      label: const Text('Import more workouts'),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: colors.accent),
                    ),
                  ),
                if (_workouts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Open a workout to edit and save it individually.',
                  ),
                  const SizedBox(height: 12),
                  for (final workout in _workouts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HistoryWorkoutTile(
                        workout: workout,
                        onTap: _importing ? null : () => _review(workout),
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryWorkoutTile extends StatelessWidget {
  const _HistoryWorkoutTile({required this.workout, required this.onTap});

  final CoachHistoryWorkout workout;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final session = workout.session;
    final entries = session.draft.exercises;
    final edits = (session.reviewEdits?['exercises'] as List?)?.cast<Map>();
    final sets = edits == null
        ? entries.fold<int>(0, (total, entry) => total + (entry.sets ?? 0))
        : edits.fold<int>(
            0,
            (total, entry) => total + (entry['sets'] as List).length,
          );
    final regions =
        (edits?.map((entry) => entry['regionLabel']) ??
                entries.map((entry) => entry.primaryTargetLabel))
            .whereType<String>()
            .where((region) => region.isNotEmpty)
            .toSet()
            .join(', ');
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(DateTime.parse(workout.date));
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey(workout.draftId),
        onTap: onTap,
        title: Text(workout.name),
        titleTextStyle: GymTypography.display(fontSize: 14, color: colors.text),
        subtitle: Text(
          [
            date,
            '$sets ${sets == 1 ? 'set' : 'sets'}',
            if (regions.isNotEmpty) regions,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitleTextStyle: GymTypography.body(
          fontSize: 12,
          color: colors.muted,
        ),
        trailing: Icon(Icons.chevron_right, color: colors.muted),
      ),
    );
  }
}
