import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import 'exercise_catalogue_tile.dart';
import '../screens/exercise_details_screen.dart';
import '../../domain/exercise_targets.dart';

Future<Map<String, dynamic>?> pickCatalogueExercise(
  BuildContext context,
  List<Map<String, dynamic>> catalogue,
) => showModalBottomSheet<Map<String, dynamic>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.gym.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .9,
      child: SafeArea(child: _ExercisePicker(catalogue: catalogue)),
    ),
  ),
);

Future<List<String>?> pickCatalogueExercises(
  BuildContext context,
  List<Map<String, dynamic>> catalogue, {
  required List<String> initialSelectedIds,
  int maxSelection = 5,
  String title = 'Select exercises',
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.gym.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .9,
      child: SafeArea(
        child: _ExercisePicker(
          catalogue: [
            for (final exercise in catalogue)
              if (exercise['isSelectable'] != false) exercise,
          ],
          multiSelect: true,
          initialSelectedIds: initialSelectedIds,
          maxSelection: maxSelection,
          title: title,
        ),
      ),
    ),
  ),
);

class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker({
    required this.catalogue,
    this.multiSelect = false,
    this.initialSelectedIds = const [],
    this.maxSelection = 5,
    this.title = 'Choose exercise',
  });

  final List<Map<String, dynamic>> catalogue;
  final bool multiSelect;
  final List<String> initialSelectedIds;
  final int maxSelection;
  final String title;

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  final _search = TextEditingController();
  late final List<String> _muscleOptions;
  late final List<String> _equipmentOptions;
  late final List<String> _difficultyOptions;
  String _muscle = '';
  String _equipment = '';
  String _difficulty = '';
  late List<String> _selectedIds;
  String? _limitMessage;

  @override
  void initState() {
    super.initState();
    _muscleOptions = _options(widget.catalogue.expand(_muscles));
    _equipmentOptions = _options(
      widget.catalogue.map(
        (exercise) => exercise['defaultEquipment'] as String?,
      ),
    );
    _difficultyOptions = _options(
      widget.catalogue.map((exercise) => exercise['difficulty'] as String?),
    );
    final available = widget.catalogue
        .map((exercise) => exercise['id'])
        .toSet();
    _selectedIds = widget.initialSelectedIds
        .map((id) => id.trim())
        .where(available.contains)
        .toSet()
        .take(widget.maxSelection)
        .toList();
  }

  static List<String> _options(Iterable<String?> labels) =>
      labels
          .whereType<String>()
          .where((label) => label.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  static Iterable<String> _muscles(Map<String, dynamic> exercise) sync* {
    final target = exercise['primaryTarget'] as Map?;
    if (target != null) {
      yield target['label'] as String;
      for (final id in exercise['secondaryTargetIds'] as List? ?? const []) {
        final label = exerciseTargetLabels[id];
        if (label != null) yield label;
      }
      return;
    }
    yield exercise['primaryMuscleGroup'] as String;
    for (final field in ['primaryMuscles', 'secondaryMuscles']) {
      final values = exercise[field] as List?;
      if (values != null) yield* values.whereType<String>();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleExercise(Map<String, dynamic> exercise) {
    final id = exercise['id'] as String?;
    if (id == null || id.isEmpty) return;
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        _limitMessage = null;
      } else if (_selectedIds.length >= widget.maxSelection) {
        _limitMessage =
            'You can select up to ${widget.maxSelection} exercises.';
      } else {
        _selectedIds.add(id);
        _limitMessage = null;
      }
    });
  }

  Future<void> _openDetails(Map<String, dynamic> exercise) async {
    final addExercise = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ExerciseDetailsScreen(
          exercise: exercise,
          canAdd: !widget.multiSelect,
        ),
      ),
    );
    if (!widget.multiSelect &&
        mounted &&
        addExercise == true &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, exercise);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final searchBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.hairline),
    );
    final terms = _search.text.toLowerCase().trim().split(RegExp(r'\s+'));
    final results = widget.catalogue.where((exercise) {
      final muscles = _muscles(exercise).toList();
      final equipment = exercise['defaultEquipment'];
      final difficulty = exercise['difficulty'];
      if ((_muscle.isNotEmpty && !muscles.contains(_muscle)) ||
          (_equipment.isNotEmpty && equipment != _equipment) ||
          (_difficulty.isNotEmpty && difficulty != _difficulty)) {
        return false;
      }
      final searchable = [
        exercise['name'],
        exercise['category'],
        equipment,
        ...muscles,
        ...?exercise['primaryMuscles'] as List?,
        ...?exercise['secondaryMuscles'] as List?,
      ].whereType<String>().join(' ').toLowerCase();
      return terms.every(searchable.contains);
    }).toList();

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 10, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: GymTypography.display(
                    fontSize: 22,
                    color: colors.text,
                  ),
                ),
                if (widget.multiSelect) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${_selectedIds.length} / ${widget.maxSelection} selected',
                    key: const Key('exercise-picker-count'),
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );

    final scrollView = CustomScrollView(
      key: const Key('exercise-picker-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (!widget.multiSelect) SliverToBoxAdapter(child: header),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
          sliver: SliverToBoxAdapter(
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Search exercises',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: colors.card,
                border: searchBorder,
                enabledBorder: searchBorder,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(_search.clear),
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
        ),
        if (widget.catalogue.isNotEmpty)
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _ExerciseFilter(
                    label: 'Muscle',
                    value: _muscle,
                    options: _muscleOptions,
                    onSelected: (value) => setState(() => _muscle = value),
                  ),
                  if (_equipmentOptions.isNotEmpty)
                    _ExerciseFilter(
                      label: 'Equipment',
                      value: _equipment,
                      options: _equipmentOptions,
                      onSelected: (value) => setState(() => _equipment = value),
                    ),
                  if (_difficultyOptions.isNotEmpty)
                    _ExerciseFilter(
                      label: 'Difficulty',
                      value: _difficulty,
                      options: _difficultyOptions,
                      onSelected: (value) =>
                          setState(() => _difficulty = value),
                    ),
                ],
              ),
            ),
          ),
        if (results.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                widget.catalogue.isEmpty
                    ? 'Exercise catalogue unavailable.'
                    : 'No exercises match these filters.',
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final exercise = results[index];
                final id = exercise['id'] as String?;
                final isSelected =
                    widget.multiSelect &&
                    id != null &&
                    _selectedIds.contains(id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ExerciseCatalogueTile(
                    key: id == null ? null : ValueKey('exercise-option-$id'),
                    exercise: exercise,
                    selected: isSelected,
                    onTap: () => widget.multiSelect
                        ? _toggleExercise(exercise)
                        : Navigator.pop(context, exercise),
                    onDetails: () => _openDetails(exercise),
                  ),
                );
              },
            ),
          ),
      ],
    );

    if (!widget.multiSelect) return scrollView;

    return Column(
      key: const Key('exercise-multi-picker'),
      children: [
        header,
        Expanded(child: scrollView),
        Material(
          color: colors.background,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_limitMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _limitMessage!,
                      key: const Key('exercise-picker-limit-notice'),
                      style: GymTypography.body(color: colors.accent),
                    ),
                  ),
                FilledButton(
                  key: const Key('exercise-picker-save'),
                  style: FilledButton.styleFrom(
                    backgroundColor: GymModeSwitch.selectedFill(context),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () =>
                      Navigator.pop(context, List<String>.of(_selectedIds)),
                  child: Text(
                    'SAVE SELECTION',
                    style: GymTypography.display(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (_selectedIds.isNotEmpty)
                  TextButton(
                    key: const Key('exercise-picker-clear'),
                    onPressed: () => setState(() {
                      _selectedIds.clear();
                      _limitMessage = null;
                    }),
                    child: const Text('Clear selection'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ExerciseFilter extends StatelessWidget {
  const _ExerciseFilter({
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final activeFill = GymModeSwitch.selectedFill(context);

    PopupMenuItem<String> menuItem(String option, String title) {
      final selected = value == option;
      return PopupMenuItem(
        value: option,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Semantics(
          selected: selected,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? activeFill : Colors.transparent,
              borderRadius: BorderRadius.circular(GymModeSwitch.optionRadius),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GymTypography.display(
                      fontSize: 13,
                      color: selected ? Colors.white : colors.text,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check, size: 16, color: Colors.white),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PopupMenuButton<String>(
        tooltip: 'Filter by ${label.toLowerCase()}',
        position: PopupMenuPosition.under,
        offset: const Offset(0, 4),
        color: colors.card,
        surfaceTintColor: Colors.transparent,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.hairline),
        ),
        onSelected: onSelected,
        itemBuilder: (_) => [
          menuItem('', 'Any ${label.toLowerCase()}'),
          for (final option in options) menuItem(option, option),
        ],
        child: Chip(
          label: Text(value.isEmpty ? label : value),
          avatar: const Icon(Icons.arrow_drop_down, size: 18),
          backgroundColor: value.isEmpty ? colors.card : activeFill,
          labelStyle: GymTypography.display(
            fontSize: 11,
            color: value.isEmpty ? colors.text : Colors.white,
          ),
          iconTheme: IconThemeData(
            color: value.isEmpty ? colors.muted : Colors.white,
          ),
          side: BorderSide(
            color: value.isEmpty ? colors.hairline : Colors.transparent,
          ),
        ),
      ),
    );
  }
}
