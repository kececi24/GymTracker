import 'package:flutter/material.dart';

import '../../../../core/widgets/detail_scaffold.dart';
import '../../../../shared/training/widgets/interactive_muscle_radar_body.dart';
import '../../../progress/domain/progress_models.dart';
import '../../../workouts/domain/exercise_targets.dart';
import '../../domain/home_metrics.dart';

/// Dedicated "Muscle Focus This Week" detail screen showing the enlarged
/// smooth-curved RadarChart (with optional last-week ghost outline and 2×3
/// percentage legend directly below) FIRST, interactive tap-to-highlight
/// callout, and a row for each target below.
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

  List<BodyMapGroup> _orderedGroups(List<BodyMapGroup> source) {
    if (source.isNotEmpty) return source;
    return [
      for (final entry in exerciseTargetLabels.entries)
        BodyMapGroup(entry.value, 0, 'starting', targetId: entry.key),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bodyMap = data;
    final groups = _orderedGroups(bodyMap?.groups ?? const <BodyMapGroup>[]);
    final prevGroups = bodyMap?.previousWeekGroups ?? const <BodyMapGroup>[];
    final previousByTarget = {
      for (final group in prevGroups) group.targetId ?? group.label: group.sets,
    };
    final previousSets = prevGroups.isEmpty
        ? null
        : [
            for (final g in groups)
              previousByTarget[g.targetId ?? g.label] ?? 0,
          ];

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
