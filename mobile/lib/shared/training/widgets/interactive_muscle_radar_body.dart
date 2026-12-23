import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/dashboard_components.dart';
import '../../../core/widgets/muscle_radar_mode_switch.dart';
import '../../../features/progress/domain/progress_models.dart';
import '../muscle_focus_value.dart';
import 'body_map_visual.dart';
import 'muscle_radar_regions.dart';
import 'radar_chart.dart';

/// Shared interactive radar with a six-region overview, detailed targets,
/// selection callout, and target rows.
///
/// Used by both `MuscleFocusDetailScreen` (from Home) and the expanded radar
/// view in `MuscleMapScreen` (from Progress).
class InteractiveMuscleRadarBody extends StatefulWidget {
  const InteractiveMuscleRadarBody({
    required this.groups,
    this.previousSets,
    this.ghostLabel = 'Last week',
    this.weeklyTargetSets = 12,
    this.subtitle,
    this.unavailable = false,
    this.dataLoaded = true,
    this.centerLabel = 'VOLUME',
    this.sectionTitle = 'Muscle Group Volume',
    this.rowsTitle = 'Weekly Sets Breakdown',
    super.key,
  });

  final List<BodyMapGroup> groups;
  final List<int>? previousSets;
  final String ghostLabel;

  /// When non-null (e.g. `12` on weekly Home view), percentages measure weekly
  /// target attainment (`12 sets = Strong`) and the callout shows sets needed
  /// to reach Strong. When `null` (multi-week Progress periods), percentages
  /// scale against the period's max muscle group.
  final int? weeklyTargetSets;
  final String? subtitle;
  final bool unavailable;
  final bool dataLoaded;
  final String centerLabel;
  final String sectionTitle;
  final String rowsTitle;

  @override
  State<InteractiveMuscleRadarBody> createState() =>
      _InteractiveMuscleRadarBodyState();
}

class _InteractiveMuscleRadarBodyState
    extends State<InteractiveMuscleRadarBody> {
  int? _selectedIndex;
  bool _detailedRadar = false;

  void _toggleSelection(int index) {
    setState(() {
      _selectedIndex = _selectedIndex == index ? null : index;
    });
  }

  void _showDetailedTarget(int index) {
    setState(() {
      _detailedRadar = true;
      _selectedIndex = index;
    });
  }

  String _tipFor({
    required BodyMapGroup group,
    required int maxSets,
    required int? previousGroupSets,
  }) {
    final target = _detailedRadar ? widget.weeklyTargetSets : null;
    if (target != null) {
      if (group.sets >= target) {
        return 'Weekly Strong target reached — great work!';
      }
      final remaining = target - group.sets;
      if (group.sets == 0) {
        return 'Log 6 sets to reach Building or $target for Strong.';
      }
      return '$remaining more ${remaining == 1 ? 'set' : 'sets'} to reach Strong.';
    }
    if (group.sets == 0) {
      return 'No sets logged for ${group.label} in this period yet.';
    }
    if (group.sets >= maxSets && maxSets > 0) {
      return 'Top trained muscle group in this period.';
    }
    final gap = maxSets - group.sets;
    final prevSuffix = previousGroupSets != null && previousGroupSets > 0
        ? ' · ${widget.ghostLabel}: $previousGroupSets'
        : '';
    return '$gap fewer ${gap == 1 ? 'set' : 'sets'} than your leading group$prevSuffix.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final brightness = Theme.of(context).brightness;
    final targetGroups = widget.groups;
    final groups = _detailedRadar
        ? targetGroups
        : MuscleRadarRegions.aggregate(targetGroups);
    final totalSets = groups.fold<int>(0, (sum, g) => sum + g.sets);
    final maxSets = groups.fold<int>(0, (best, g) => math.max(best, g.sets));
    final targetPrev = widget.previousSets;
    final alignedPrevious =
        targetPrev != null && targetPrev.length == targetGroups.length;
    final prev = !alignedPrevious
        ? null
        : _detailedRadar
        ? targetPrev
        : [
            for (final region in MuscleRadarRegions.aggregate([
              for (var i = 0; i < targetGroups.length; i++)
                BodyMapGroup(
                  targetGroups[i].label,
                  targetPrev[i],
                  targetGroups[i].status,
                  targetId: targetGroups[i].targetId,
                ),
            ]))
              region.sets,
          ];
    final hasGhost = prev != null && prev.any((s) => s > 0);
    final maxPrev = hasGhost ? prev.fold<int>(0, math.max) : 0;

    final weeklyTarget = _detailedRadar ? widget.weeklyTargetSets : null;
    final targetScale = weeklyTarget != null
        ? math.max(weeklyTarget, math.max(maxSets, maxPrev))
        : math.max(maxSets, maxPrev);

    final detailMaxSets = targetGroups.fold<int>(
      0,
      (best, g) => math.max(best, g.sets),
    );
    final detailMaxPrev = alignedPrevious
        ? targetPrev.fold<int>(0, math.max)
        : 0;
    final detailScale = widget.weeklyTargetSets != null
        ? math.max(
            widget.weeklyTargetSets!,
            math.max(detailMaxSets, detailMaxPrev),
          )
        : math.max(detailMaxSets, detailMaxPrev);
    final detailPercents = [
      for (final g in targetGroups)
        detailScale == 0
            ? 0
            : ((g.sets / detailScale) * 100).round().clamp(0, 100),
    ];

    final pointColors = [
      for (final g in groups) BodyMapVisual.muscleColor(g.label, brightness),
    ];
    final percents = [
      for (final g in groups)
        targetScale == 0
            ? 0
            : ((g.sets / targetScale) * 100).round().clamp(0, 100),
    ];
    final ghostValues = hasGhost
        ? [
            for (final s in prev)
              targetScale == 0
                  ? 0.0
                  : ((s / targetScale) * 100).clamp(0.0, 100.0),
          ]
        : null;

    const fallbackRoles = [
      MuscleColorRole.electric,
      MuscleColorRole.accent,
      MuscleColorRole.amber,
      MuscleColorRole.purple,
      MuscleColorRole.green,
      MuscleColorRole.peach,
    ];
    final radarValues = [
      for (var i = 0; i < groups.length; i++)
        MuscleFocusValue(
          label: groups[i].label.toUpperCase(),
          sets: groups[i].sets,
          value: percents[i].toDouble(),
          colorRole: fallbackRoles[i % fallbackRoles.length],
        ),
    ];
    final radarSummary = [
      for (var i = 0; i < groups.length; i++)
        '${groups[i].label} ${percents[i]}% (${groups[i].sets} sets)',
    ].join(', ');

    final selectedIdx =
        _selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < groups.length
        ? _selectedIndex
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardCard(
          key: const Key('muscle-focus-detail-radar-card'),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardSectionLabel(
                label: widget.sectionTitle,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    !widget.dataLoaded
                        ? (widget.unavailable ? 'UNAVAILABLE' : 'LOADING')
                        : '$totalSets ${totalSets == 1 ? 'SET' : 'SETS'}',
                    style: GymTypography.display(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              if (hasGhost) ...[
                const SizedBox(height: 6),
                Row(
                  key: const Key('muscle-focus-ghost-legend'),
                  children: [
                    Container(width: 14, height: 2, color: colors.accent),
                    const SizedBox(width: 5),
                    Text(
                      'Current',
                      style: GymTypography.body(
                        fontSize: 10.5,
                        color: colors.muted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '---',
                      style: GymTypography.display(
                        fontSize: 11,
                        color: colors.muted,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.ghostLabel,
                      style: GymTypography.body(
                        fontSize: 10.5,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final chartSize = constraints.maxWidth
                      .clamp(220.0, 320.0)
                      .toDouble();
                  return Center(
                    child: RadarChart(
                      key: const Key('muscle-focus-detail-radar'),
                      data: radarValues,
                      pointColors: pointColors,
                      ghostValues: ghostValues,
                      size: chartSize,
                      radiusFraction: 0.34,
                      minVisualFraction: 0.18,
                      smoothCurve: true,
                      selectedIndex: selectedIdx,
                      onSelectIndex: _toggleSelection,
                      centerLabel: widget.centerLabel,
                      semanticLabel:
                          'Muscle group volume radar chart: $radarSummary',
                    ),
                  );
                },
              ),
              if (!_detailedRadar) ...[
                const SizedBox(height: 12),
                Text(
                  'Compared with your most trained region',
                  style: GymTypography.body(fontSize: 11, color: colors.muted),
                ),
              ],
              const SizedBox(height: 12),
              LayoutBuilder(
                key: const Key('muscle-focus-radar-percentages'),
                builder: (context, constraints) {
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                  final columns = largeText
                      ? (constraints.maxWidth < 290 ? 1 : 2)
                      : (constraints.maxWidth < 260 ? 2 : 3);
                  const spacing = 10.0;
                  final cellWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < groups.length; i++)
                        SizedBox(
                          key: Key(
                            'muscle-focus-radar-legend-${groups[i].label.toLowerCase()}',
                          ),
                          width: cellWidth,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _toggleSelection(i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: selectedIdx == i
                                    ? pointColors[i].withValues(alpha: 0.14)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: selectedIdx == i
                                    ? Border.all(
                                        color: pointColors[i].withValues(
                                          alpha: 0.5,
                                        ),
                                      )
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: pointColors[i],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            groups[i].label.toUpperCase(),
                                            style: GymTypography.display(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: colors.text,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            '${percents[i]}%',
                                            style: GymTypography.display(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: pointColors[i],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              MuscleRadarModeSwitch(
                key: const Key('muscle-focus-radar-mode-switch'),
                detailed: _detailedRadar,
                onChanged: (detailed) => setState(() {
                  _detailedRadar = detailed;
                  _selectedIndex = null;
                }),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: selectedIdx == null
                    ? Padding(
                        key: const ValueKey('tap-hint'),
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          'Tap any muscle on the radar or below to inspect sets and progress.',
                          style: GymTypography.body(
                            fontSize: 11,
                            color: colors.muted,
                          ),
                        ),
                      )
                    : Padding(
                        key: ValueKey('callout-$selectedIdx'),
                        padding: const EdgeInsets.only(top: 14),
                        child: _MuscleSelectionCallout(
                          group: groups[selectedIdx],
                          color: pointColors[selectedIdx],
                          percent: percents[selectedIdx],
                          weeklyTargetSets: weeklyTarget,
                          previousSets: hasGhost ? prev[selectedIdx] : null,
                          ghostLabel: widget.ghostLabel,
                          tip: _tipFor(
                            group: groups[selectedIdx],
                            maxSets: maxSets,
                            previousGroupSets: hasGhost
                                ? prev[selectedIdx]
                                : null,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (_detailedRadar) ...[
          const SizedBox(height: 14),
          DashboardCard(
            key: const Key('muscle-focus-detail-rows-card'),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardSectionLabel(label: widget.rowsTitle),
                if (widget.subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    widget.subtitle!,
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                for (var i = 0; i < targetGroups.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _MuscleFocusDetailRow(
                    key: Key(
                      'muscle-focus-detail-row-${targetGroups[i].label.toLowerCase()}',
                    ),
                    group: targetGroups[i],
                    color: BodyMapVisual.muscleColor(
                      targetGroups[i].label,
                      brightness,
                    ),
                    targetScale: detailScale,
                    percent: detailPercents[i],
                    selected: _detailedRadar && selectedIdx == i,
                    onTap: () => _showDetailedTarget(i),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MuscleSelectionCallout extends StatelessWidget {
  const _MuscleSelectionCallout({
    required this.group,
    required this.color,
    required this.percent,
    required this.weeklyTargetSets,
    required this.previousSets,
    required this.ghostLabel,
    required this.tip,
  });

  final BodyMapGroup group;
  final Color color;
  final int percent;
  final int? weeklyTargetSets;
  final int? previousSets;
  final String ghostLabel;
  final String tip;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final statusTitle = weeklyTargetSets != null
        ? BodyMapVisual.statusLabel(group.status)
        : '$percent% of peak';
    final headline = weeklyTargetSets != null
        ? '${group.label} · ${group.sets} / $weeklyTargetSets sets · $statusTitle'
        : '${group.label} · ${group.sets} ${group.sets == 1 ? 'set' : 'sets'} · $statusTitle';

    return Container(
      key: const Key('muscle-focus-selection-callout'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headline,
                  style: GymTypography.display(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            tip,
            style: GymTypography.body(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.text.withValues(alpha: 0.85),
            ),
          ),
          if (previousSets != null && weeklyTargetSets != null) ...[
            const SizedBox(height: 4),
            Text(
              '$ghostLabel: $previousSets ${previousSets == 1 ? 'set' : 'sets'}',
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _MuscleFocusDetailRow extends StatelessWidget {
  const _MuscleFocusDetailRow({
    required this.group,
    required this.color,
    required this.targetScale,
    required this.percent,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final BodyMapGroup group;
  final Color color;
  final int targetScale;
  final int percent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final ratio = targetScale == 0
        ? 0.0
        : (group.sets / targetScale).clamp(0.0, 1.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? 0.16 : 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: selected ? 0.85 : 0.28),
              width: selected ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      group.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: GymTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${group.sets} ${group.sets == 1 ? 'set' : 'sets'}',
                    style: GymTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: group.sets > 0
                          ? color
                          : color.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
