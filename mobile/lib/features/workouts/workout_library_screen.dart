import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import '../../core/widgets/gym_mode_switch.dart';
import '../../core/widgets/set_count_label.dart';
import '../progress/presentation/progress_formatters.dart';
import 'training_programs.dart';

class WorkoutLibraryScreen extends StatefulWidget {
  const WorkoutLibraryScreen({
    required this.onBack,
    required this.onStart,
    required this.programs,
    required this.history,
    required this.onEdit,
    required this.onCreate,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              key: const Key('workout-library-screen'),
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                _header(context),
                const SizedBox(height: 16),
                if (_movement != null && selected != null)
                  _history(context, selected, _movement!)
                else if (selected != null)
                  _detail(context, selected)
                else
                  _browse(context),
              ],
            ),
          ),
          if (selected != null && _movement == null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.background,
                border: Border(top: BorderSide(color: colors.hairline)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _primaryButton(
                  context,
                  'Start Workout',
                  () => widget.onStart(selected),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final colors = context.gym;
    final selected = _selected;
    final title = _movement ?? selected?.name ?? 'LIBRARY';
    final eyebrow = _movement != null
        ? selected!.name
        : selected?.category ?? 'GYMVIA';
    return Row(
      children: [
        Semantics(
          button: true,
          container: true,
          excludeSemantics: true,
          label: 'Back to workouts',
          child: InkWell(
            key: const Key('library-back'),
            onTap: _back,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.card,
                border: Border.all(color: colors.text.withValues(alpha: .12)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.arrow_back, size: 18, color: colors.text),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: GymTypography.display(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: colors.accent,
                  letterSpacing: 1.44,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.display(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
        if (selected == null) ...[
          const SizedBox(width: 12),
          IconButton.outlined(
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
        ] else if (_movement == null && selected.versionId != null)
          TextButton(
            onPressed: () => widget.onEdit(selected),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Edit'),
          ),
      ],
    );
  }

  Map<TrainingProgram, int> _lastUsedPrograms(List<TrainingProgram> programs) {
    final lastUsedByVersion = <String, DateTime>{};
    for (final workout in widget.history) {
      final version = workout['programVersionId'];
      final performed = workout['performedAtUtc'];
      if (version is! String || performed is! String) continue;
      final date = DateTime.tryParse(performed);
      if (date == null) continue;
      final previous = lastUsedByVersion[version];
      if (previous == null || date.isAfter(previous)) {
        lastUsedByVersion[version] = date;
      }
    }

    int lastUsed(TrainingProgram program) {
      var latest = 0;
      for (final version in {...program.versionIds, ?program.versionId}) {
        final date = lastUsedByVersion[version]?.millisecondsSinceEpoch ?? 0;
        if (date > latest) latest = date;
      }
      return latest;
    }

    return {for (final program in programs) program: lastUsed(program)};
  }

  void _sortMyPrograms(
    List<TrainingProgram> programs,
    Map<TrainingProgram, int> lastUsed,
  ) {
    programs.sort((a, b) {
      if (_recentlyUsed) {
        final recent = lastUsed[b]!.compareTo(lastUsed[a]!);
        if (recent != 0) return recent;
      }
      final created = (b.createdAtUtc?.millisecondsSinceEpoch ?? 0).compareTo(
        a.createdAtUtc?.millisecondsSinceEpoch ?? 0,
      );
      return created == 0 ? a.name.compareTo(b.name) : created;
    });
  }

  Widget _browse(BuildContext context) {
    final colors = context.gym;
    final programs = widget.programs
        .where((program) => (program.versionId == null) == _showTemplates)
        .toList();
    TrainingProgram? lastUsedProgram;
    if (!_showTemplates) {
      final lastUsed = _lastUsedPrograms(programs);
      _sortMyPrograms(programs, lastUsed);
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
        if (_exerciseRegion(exercise) case final region?)
          exercise['id']: region,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GymModeSwitch(
          first: const (
            label: 'My Programs',
            semanticLabel: 'My Programs',
            key: Key('workout-library-my-programs'),
            width: 111,
          ),
          second: const (
            label: 'Templates',
            semanticLabel: 'Templates',
            key: Key('workout-library-templates'),
            width: 95,
          ),
          secondSelected: _showTemplates,
          onChanged: (showTemplates) =>
              setState(() => _showTemplates = showTemplates),
        ),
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              _showTemplates ? 'No templates available' : 'No programs yet',
              textAlign: TextAlign.center,
              style: GymTypography.body(color: colors.muted),
            ),
          ),
          if (!_showTemplates) ...[
            _primaryButton(context, 'Create a program', widget.onCreate),
            TextButton(
              onPressed: () => setState(() => _showTemplates = true),
              child: const Text('Browse templates'),
            ),
          ],
        ] else
          for (final program in programs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _programRow(
                context,
                program,
                regions: {
                  for (final id in program.exerciseIds)
                    if (regions[id] case final region?) region,
                }.join(' · '),
                lastUsed: identical(program, lastUsedProgram),
              ),
            ),
      ],
    );
  }

  String? _exerciseRegion(Map<String, dynamic> exercise) {
    final target = exercise['primaryTarget'];
    final region = target is Map ? (target['label'] as String?)?.trim() : null;
    if (region != null && region.isNotEmpty) return region;
    final group = (exercise['primaryMuscleGroup'] as String?)?.trim();
    return group == null || group.isEmpty ? null : group;
  }

  String _programCounts(TrainingProgram program) {
    final exercises = program.moves.length;
    final totalSets = program.targetSets.fold<int>(
      0,
      (total, sets) => total + sets,
    );
    return '$exercises ${exercises == 1 ? 'exercise' : 'exercises'} · ${formatSetCount(totalSets)}';
  }

  Widget _programRow(
    BuildContext context,
    TrainingProgram program, {
    required String regions,
    required bool lastUsed,
  }) {
    final colors = context.gym;
    final category = program.category.trim();
    final label = lastUsed
        ? 'Last used'
        : _showTemplates && category.isNotEmpty && category != 'My Program'
        ? category
        : null;
    return Material(
      key: Key('program-card-${program.name}'),
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: Key('explore-${program.name}'),
              onTap: () => _showFromTop(() => _selected = program),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label != null) ...[
                      Text(
                        label,
                        style: GymTypography.display(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    Text(
                      program.name,
                      style: GymTypography.display(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    if (regions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        regions,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.text,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      _programCounts(program),
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              key: Key('start-program-${program.name}'),
              onPressed: () => widget.onStart(program),
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: GymModeSwitch.selectedFill(context),
                foregroundColor: Colors.white,
              ),
              child: const Text('Start'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detail(BuildContext context, TrainingProgram program) {
    final colors = context.gym;
    final description = program.description.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _programCounts(program),
          style: GymTypography.body(fontSize: 13, color: colors.text),
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            description,
            style: GymTypography.body(
              fontSize: 13,
              color: colors.muted,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'EXERCISES',
          style: GymTypography.display(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < program.moves.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: _moveRow(context, i, program.moves[i]),
          ),
      ],
    );
  }

  Widget _moveRow(BuildContext context, int index, String move) {
    final colors = context.gym;
    return InkWell(
      onTap: () => _showFromTop(() => _movement = move),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        constraints: const BoxConstraints(minHeight: 53),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          children: [
            Text(
              '${index + 1}'.padLeft(2, '0'),
              style: GymTypography.display(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                move,
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
            Text(
              'History',
              style: GymTypography.body(fontSize: 9, color: colors.muted),
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_forward, size: 16, color: colors.accent),
          ],
        ),
      ),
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
          height: 86,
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
            height: 62,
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

  Widget _primaryButton(BuildContext context, String text, VoidCallback onTap) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: GymModeSwitch.selectedFill(context),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Text(
        text,
        style: GymTypography.display(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }
}
