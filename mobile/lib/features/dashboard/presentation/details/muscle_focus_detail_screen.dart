import 'package:flutter/material.dart';

import '../../../history/progress_repository.dart';
import '../../domain/home_metrics.dart';
import '../widgets/interactive_muscle_radar_body.dart';
import 'detail_scaffold.dart';

/// Dedicated "Muscle Focus This Week" detail screen showing the enlarged
/// smooth-curved RadarChart (with optional last-week ghost outline and 2×3
/// percentage legend directly below) FIRST, interactive tap-to-highlight
/// callout, and all 6 colorful muscle groups as single rows in order below.
class MuscleFocusDetailScreen extends StatelessWidget {
  const MuscleFocusDetailScreen({
    required this.data,
    required this.unavailable,
    super.key,
  });

  final BodyMapData? data;
  final bool unavailable;

  /// Weekly "Strong" set target (matches backend `BodyMapResponse` >= 12 sets).
  static const int weeklyTargetSets = 12;

  static const _orderedLabels = [
    'Back',
    'Chest',
    'Shoulders',
    'Arms',
    'Core',
    'Legs',
  ];

  List<BodyMapGroup> _orderedGroups(List<BodyMapGroup> source) {
    final byLower = {for (final g in source) g.label.trim().toLowerCase(): g};
    return [
      for (final label in _orderedLabels)
        byLower[label.toLowerCase()] ?? BodyMapGroup(label, 0, 'starting'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bodyMap = data;
    final groups = _orderedGroups(bodyMap?.groups ?? const <BodyMapGroup>[]);
    final prevGroups = bodyMap?.previousWeekGroups ?? const <BodyMapGroup>[];
    final previousSets = prevGroups.isEmpty
        ? null
        : [for (final g in _orderedGroups(prevGroups)) g.sets];

    return HomeWidgetDetailScaffold(
      screenKey: const Key('muscle-focus-detail-screen'),
      backKey: const Key('muscle-focus-detail-back'),
      headerLabel: 'Muscle Focus This Week',
      child: InteractiveMuscleRadarBody(
        groups: groups,
        previousSets: previousSets,
        ghostLabel: 'Last week',
        weeklyTargetSets: weeklyTargetSets,
        dataLoaded: bodyMap != null,
        unavailable: unavailable,
        subtitle: bodyMap == null
            ? (unavailable
                  ? 'Could not load weekly muscle focus.'
                  : 'Loading weekly muscle focus…')
            : muscleFocusNudge(bodyMap),
      ),
    );
  }
}
