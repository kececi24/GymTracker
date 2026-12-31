import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../shared/training/muscle_focus_value.dart';
import '../../../../shared/training/widgets/body_map_visual.dart';
import '../../../../shared/training/muscle_color_role_theme.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../../../shared/training/widgets/muscle_radar_regions.dart';
import '../../../../shared/training/widgets/radar_chart.dart';
import '../../domain/progress_models.dart';
import 'progress_chart_style.dart';

class ProgressMuscleRadar extends StatelessWidget {
  const ProgressMuscleRadar({
    required this.muscles,
    required this.detailed,
    required this.onOpen,
    required this.onModeChanged,
    super.key,
  });

  final List<MuscleCount> muscles;
  final bool detailed;
  final VoidCallback onOpen;
  final ValueChanged<bool> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final radar = detailed
        ? progressRadarValues(muscles)
        : _simpleRadarValues(muscles);
    final radarColors = detailed
        ? null
        : [
            for (final item in radar)
              BodyMapVisual.muscleColor(
                item.label,
                Theme.of(context).brightness,
              ),
          ];
    final radarSummary = radar
        .map((item) => '${item.label} ${item.value.round()}%')
        .join(', ');
    return GymViaCard(
      key: const Key('progress-muscle-radar-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text('MUSCLE BALANCE', style: progressChartLabel(colors)),
              TextButton.icon(
                key: const Key('progress-full-muscle-map'),
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_full, size: 16),
                label: const Text('Full Map'),
              ),
            ],
          ),
          Semantics(
            button: true,
            label: 'Open expanded muscle map',
            child: InkWell(
              key: const Key('progress-muscle-map-preview'),
              onTap: onOpen,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SETS BY MUSCLE GROUP',
                    style: progressChartLabel(colors),
                  ),
                  Center(
                    child: RadarChart(
                      data: radar,
                      pointColors: radarColors,
                      size: 220,
                      minVisualFraction: 0.18,
                      semanticLabel:
                          'Sets by muscle group radar chart: $radarSummary',
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!detailed) ...[
            const SizedBox(height: 12),
            Text(
              'Compared with your most trained region',
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            key: const Key('progress-muscle-radar-percentages'),
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final (index, item) in radar.indexed)
                _MuscleLegendItem(item: item, color: radarColors?[index]),
            ],
          ),
          const SizedBox(height: 12),
          GymViaSegmentedPill<bool>(
            key: const Key('progress-muscle-radar-mode-switch'),
            height: 58,
            expand: true,
            options: const [
              GymViaPillOption(
                value: false,
                label: 'Simple',
                semanticLabel: 'Simple radar view',
                key: Key('muscle-radar-mode-simple'),
              ),
              GymViaPillOption(
                value: true,
                label: 'Detailed',
                semanticLabel: 'Detailed radar view',
                key: Key('muscle-radar-mode-detailed'),
              ),
            ],
            selected: detailed,
            onSelected: onModeChanged,
            style: GymViaPillStyle.softTinted,
          ),
        ],
      ),
    );
  }
}

List<MuscleFocusValue> progressRadarValues(List<MuscleCount> muscles) {
  const roles = [
    MuscleColorRole.accent,
    MuscleColorRole.peach,
    MuscleColorRole.electric,
    MuscleColorRole.purple,
    MuscleColorRole.green,
    MuscleColorRole.amber,
  ];
  final maxSets = muscles.fold<int>(
    0,
    (best, item) => math.max(best, item.sets),
  );
  return [
    for (final (index, item) in muscles.indexed)
      MuscleFocusValue(
        label: item.label,
        targetId: item.targetId,
        sets: item.sets,
        value: maxSets == 0 ? 0 : item.sets / maxSets * 100,
        colorRole: roles[index % roles.length],
      ),
  ];
}

List<MuscleFocusValue> _simpleRadarValues(List<MuscleCount> muscles) {
  final regions = MuscleRadarRegions.aggregate([
    for (final item in muscles)
      BodyMapGroup(item.label, item.sets, 'rest', targetId: item.targetId),
  ]);
  const roles = [
    MuscleColorRole.accent,
    MuscleColorRole.peach,
    MuscleColorRole.electric,
    MuscleColorRole.purple,
    MuscleColorRole.green,
    MuscleColorRole.amber,
  ];
  final maxSets = regions.fold<int>(
    0,
    (best, item) => math.max(best, item.sets),
  );
  return [
    for (final (index, item) in regions.indexed)
      MuscleFocusValue(
        label: item.label,
        sets: item.sets,
        value: maxSets == 0 ? 0 : item.sets / maxSets * 100,
        colorRole: roles[index],
      ),
  ];
}

class _MuscleLegendItem extends StatelessWidget {
  const _MuscleLegendItem({required this.item, this.color});

  final MuscleFocusValue item;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = this.color ?? item.colorRole.resolve(colors);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${item.label} ',
                  style: TextStyle(color: colors.text),
                ),
                TextSpan(
                  text: '${item.value.round()}%',
                  style: TextStyle(color: color),
                ),
              ],
            ),
            style: GymTypography.display(
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
