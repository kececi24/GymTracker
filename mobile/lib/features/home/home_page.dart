import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/widgets/coming_soon.dart';
import '../dashboard/domain/home_models.dart';
import '../dashboard/presentation/home_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({this.anatomyBuilder, super.key});

  final AnatomyBuilder? anatomyBuilder;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Set<int> _completedLifts = {0, 1};
  BodyMeasurements _bodyMeasurements = const BodyMeasurements();
  bool _showMorphControls = false;

  void _toggleLift(int index) {
    setState(() {
      if (!_completedLifts.add(index)) {
        _completedLifts.remove(index);
      }
    });
  }

  void _openMuscleMap() {
    showComingSoonSnackBar(context, 'Expanded muscle map');
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: buildGymTheme(Brightness.dark),
      child: Scaffold(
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
          anatomyBuilder: widget.anatomyBuilder,
        ),
      ),
    );
  }
}
