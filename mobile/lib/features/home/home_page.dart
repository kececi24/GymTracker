import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/domain/home_models.dart';
import '../dashboard/presentation/home_tab.dart';
import '../dashboard/presentation/muscle_map_screen.dart';
import '../history/progress_repository.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({this.anatomyBuilder, super.key});

  final AnatomyBuilder? anatomyBuilder;

  @override
  ConsumerState<HomePage> createState() => HomePageState();
}

class HomePageState extends ConsumerState<HomePage> {
  final Set<int> _completedLifts = {0, 1};
  BodyMeasurements _bodyMeasurements = const BodyMeasurements();
  bool _showMorphControls = false;
  List<MuscleFocusValue> _muscles = [
    for (final (index, label) in ['BACK', 'CHEST', 'SHOULDERS', 'ARMS', 'CORE', 'LEGS'].indexed)
      MuscleFocusValue(label: label, value: 0, colorRole: MuscleColorRole.values[index]),
  ];

  @override
  void initState() { super.initState(); _loadMuscles(); }

  Future<void> _loadMuscles() async {
    try {
      final counts = await ref.read(progressRepositoryProvider).currentWeekMuscles();
      if (!mounted) return;
      final max = counts.fold<int>(0, (n, m) => m.sets > n ? m.sets : n);
      setState(() => _muscles = [
        for (final (index, item) in counts.indexed)
          MuscleFocusValue(label: item.label.toUpperCase(), sets: item.sets,
            value: max == 0 ? 0 : item.sets * 100 / max,
            colorRole: MuscleColorRole.values[index % MuscleColorRole.values.length]),
      ]);
    } catch (_) {
      if (mounted) setState(() => _muscles = []);
    }
  }

  void refresh() => _loadMuscles();

  void _toggleLift(int index) {
    setState(() {
      if (!_completedLifts.add(index)) {
        _completedLifts.remove(index);
      }
    });
  }

  void _openMuscleMap() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (routeContext) =>
      MuscleMapScreen(values: _muscles, onBack: () => Navigator.of(routeContext).pop())));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: HomeTab(
        completedWorkoutIndexes: _completedLifts,
        measurements: _bodyMeasurements,
        showMorphControls: _showMorphControls,
        onToggleWorkout: _toggleLift,
        onMeasurementsChanged: (value) {
          setState(() => _bodyMeasurements = value);
        },
        onMorphControlsChanged: (value) {
          setState(() => _showMorphControls = value);
        },
        onOpenMuscleMap: _openMuscleMap,
        muscleFocus: _muscles,
        anatomyBuilder: widget.anatomyBuilder,
      ),
    );
  }
}
