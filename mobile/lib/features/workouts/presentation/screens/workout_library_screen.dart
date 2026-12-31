import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../../progress/presentation/progress_formatters.dart';
import '../../domain/training_programs.dart';
import '../../domain/workout_library_rules.dart';
import '../widgets/shared_program_widgets.dart';
import '../widgets/workout_library_button.dart';
import '../widgets/workout_library_header.dart';
import '../widgets/workout_program_row.dart';
import 'workout_details_screen.dart';

class WorkoutLibraryScreen extends StatefulWidget {
  const WorkoutLibraryScreen({
    required this.onBack,
    required this.onStart,
    required this.programs,
    required this.history,
    required this.onEdit,
    required this.onCreate,
    this.onSaveAsProgram,
    this.onSharePublicly,
    this.onBrowsePublicPlans,
    this.catalogue = const [],
    this.imperial = false,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<TrainingProgram> onStart;
  final List<TrainingProgram> programs;
  final List<Map<String, dynamic>> catalogue;
  final List<Map<String, dynamic>> history;
  final ValueChanged<TrainingProgram> onEdit;
  final VoidCallback onCreate;
  final ValueChanged<TrainingProgram>? onSaveAsProgram;
  final ValueChanged<TrainingProgram>? onSharePublicly;
  final VoidCallback? onBrowsePublicPlans;
  final bool imperial;

  @override
  State<WorkoutLibraryScreen> createState() => _WorkoutLibraryScreenState();
}

class _WorkoutLibraryScreenState extends State<WorkoutLibraryScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _showTemplates = false;
  bool _recentlyUsed = false;
  TrainingProgram? _selected;
  String? _movement;

  @override
  void didUpdateWidget(covariant WorkoutLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = _selected;
    if (selected == null || identical(oldWidget.programs, widget.programs)) {
      return;
    }
    _selected =
        widget.programs
            .where((program) => program.id == selected.id)
            .firstOrNull ??
        selected;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _showFromTop(VoidCallback update) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(update);
  }

  VoidCallback? _saveAsProgramFor(TrainingProgram program) {
    final save = widget.onSaveAsProgram;
    return save == null ? null : () => save(program);
  }

  void _back() {
    if (_movement != null) {
      _showFromTop(() => _movement = null);
    } else if (_selected != null) {
      _showFromTop(() => _selected = null);
    } else {
      widget.onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final selected = _selected;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        gradient: RadialGradient(
          center: const Alignment(1, -1),
          radius: 0.9,
          colors: [colors.accent.withValues(alpha: .12), colors.background],
          stops: const [0, 1],
        ),
      ),
      child: selected != null && _movement == null
          ? WorkoutDetailsScreen(
              program: selected,
              scrollController: _scrollController,
              onBack: _back,
              onStart: () => widget.onStart(selected),
              onEdit: () => widget.onEdit(selected),
              onSaveAsProgram: _saveAsProgramFor(selected),
              onSharePublicly: widget.onSharePublicly == null
                  ? null
                  : () => widget.onSharePublicly!(selected),
              onExercise: (move) => _showFromTop(() => _movement = move),
            )
          : ListView(
              key: const Key('workout-library-screen'),
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                WorkoutLibraryHeader(
                  title: _movement ?? 'LIBRARY',
                  eyebrow: selected?.name ?? 'GYMVIA',
                  onBack: _back,
                  action: selected == null
                      ? Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: IconButton.outlined(
                            key: const Key('workout-library-create'),
                            tooltip: 'Create program',
                            onPressed: widget.onCreate,
                            style: IconButton.styleFrom(
                              minimumSize: const Size.square(48),
                              backgroundColor: colors.card,
                              foregroundColor: colors.accent,
                              side: BorderSide(color: colors.hairline),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 22),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 16),
                if (_movement != null && selected != null)
                  _history(context, selected, _movement!)
                else
                  _browse(context),
              ],
            ),
    );
  }

  Widget _browse(BuildContext context) {
    final colors = context.gym;
    final programs = widget.programs
        .where((program) => (program.versionId == null) == _showTemplates)
        .toList();
    TrainingProgram? lastUsedProgram;
    if (!_showTemplates) {
      final lastUsed = lastUsedPrograms(programs, widget.history);
      sortMyPrograms(programs, lastUsed, recentlyUsed: _recentlyUsed);
      var latest = 0;
      for (final program in programs) {
        final usedAt = lastUsed[program]!;
        if (usedAt > latest) {
          latest = usedAt;
          lastUsedProgram = program;
        }
      }
    }
    final regions = <Object?, String>{
      for (final exercise in widget.catalogue)
        exercise['id']: ?exerciseRegion(exercise),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GymViaSegmentedPill<bool>(
          selected: _showTemplates,
          onSelected: (value) => setState(() => _showTemplates = value),
          height: 58,
          expand: true,
          horizontalPadding: 4,
          style: GymViaPillStyle.softTinted,
          options: const [
            GymViaPillOption(
              value: false,
              label: 'My Programs',
              key: Key('workout-library-my-programs'),
            ),
            GymViaPillOption(
              value: true,
              label: 'Templates',
              key: Key('workout-library-templates'),
            ),
          ],
        ),
        if (widget.onBrowsePublicPlans != null) ...[
          const SizedBox(height: 8),
          SharedProgramSecondaryButton(
            key: const Key('workout-library-public-plans'),
            text: 'Browse public plans',
            onTap: widget.onBrowsePublicPlans,
          ),
        ],
        if (!_showTemplates && programs.length > 1)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PopupMenuButton<bool>(
              tooltip: 'Sort programs',
              onSelected: (recent) => setState(() => _recentlyUsed = recent),
              initialValue: _recentlyUsed,
              itemBuilder: (_) => const [
                PopupMenuItem(value: false, child: Text('Newest first')),
                PopupMenuItem(value: true, child: Text('Recently used')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _recentlyUsed ? 'Recently used' : 'Newest first',
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.expand_more, size: 18, color: colors.muted),
                  ],
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 12),
        if (programs.isEmpty) ...[
          GymViaCard(
            child: Column(
              children: [
                Icon(
                  _showTemplates
                      ? Icons.grid_view_rounded
                      : Icons.fitness_center_rounded,
                  color: colors.accent,
                ),
                const SizedBox(height: 8),
                Text(
                  _showTemplates ? 'No templates available' : 'No programs yet',
                  textAlign: TextAlign.center,
                  style: GymTypography.display(
                    fontSize: 16,
                    color: colors.text,
                  ),
                ),
                if (!_showTemplates)
                  Text(
                    'Create a routine or start from a template.',
                    textAlign: TextAlign.center,
                    style: GymTypography.body(
                      fontSize: 13,
                      color: colors.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (!_showTemplates) ...[
            WorkoutLibraryButton(
              text: 'Create a program',
              onTap: widget.onCreate,
            ),
            TextButton(
              onPressed: () => setState(() => _showTemplates = true),
              child: const Text('Browse templates'),
            ),
          ],
        ] else
          for (final program in programs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: WorkoutProgramRow(
                program: program,
                showTemplates: _showTemplates,
                onPreview: () => _showFromTop(() => _selected = program),
                onStart: () => widget.onStart(program),
                regions: {for (final id in program.exerciseIds) ?regions[id]}
                    .join(' · '),
                lastUsed: identical(program, lastUsedProgram),
              ),
            ),
      ],
    );
  }

  Widget _history(
    BuildContext context,
    TrainingProgram program,
    String movement,
  ) {
    final colors = context.gym;
    final exerciseIndex = program.moves.indexOf(movement);
    final exerciseId = exerciseIndex < 0
        ? ''
        : program.exerciseIds[exerciseIndex];
    final history = <MovementRecord>[
      for (final workout in widget.history)
        for (final raw in (workout['sets'] as List? ?? []))
          if ((raw as Map)['exerciseId'] == exerciseId)
            MovementRecord(
              (workout['performedAtUtc'] as String).split('T').first,
              formatSetLoad(
                (raw['loadKg'] as num?)?.toDouble(),
                imperial: widget.imperial,
              ),
              raw['repetitions'] as int,
            ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 86),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.accent.withValues(alpha: .25)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.trending_up,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RECENT PROGRESS',
                      style: GymTypography.display(
                        fontSize: 8,
                        color: colors.muted,
                        letterSpacing: .8,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      history.isEmpty
                          ? 'No recorded sets'
                          : history.first.weight,
                      style: GymTypography.display(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '',
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.green,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'LIFT HISTORY',
          style: GymTypography.display(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < history.length; i++)
          Container(
            constraints: const BoxConstraints(minHeight: 62),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.hairline),
            ),
            child: Row(
              children: [
                Text(
                  '${i + 1}'.padLeft(2, '0'),
                  style: GymTypography.display(
                    fontSize: 11,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        history[i].weight,
                        style: GymTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        '${history[i].reps} reps',
                        style: GymTypography.body(
                          fontSize: 9,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  history[i].date,
                  style: GymTypography.body(fontSize: 9, color: colors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
