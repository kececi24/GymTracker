import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/home_demo_data.dart';
import 'dashboard_components.dart';

/// Temporary visual preview of unused dashboard widgets (`ProgressRing` and
/// `WorkoutTile` fed by `home_demo_data.dart`) shown at the bottom of the Home
/// screen so you can decide whether to keep or delete them.
class UnusedComponentsPreview extends StatefulWidget {
  const UnusedComponentsPreview({this.motivation, super.key});

  final String? motivation;

  @override
  State<UnusedComponentsPreview> createState() =>
      _UnusedComponentsPreviewState();
}

class _UnusedComponentsPreviewState extends State<UnusedComponentsPreview> {
  final Set<int> _completedIndices = {0};

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      key: const Key('home-unused-components-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Divider(height: 1, color: colors.hairline),
        const SizedBox(height: 14),
        DashboardSectionLabel(
          label: 'Unused Components Preview',
          trailing: Text(
            'Temp',
            style: GymTypography.body(fontSize: 10, color: colors.muted),
          ),
        ),
        const SizedBox(height: 10),
        DashboardCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DashboardSectionLabel(
                label: 'ProgressRing (homeProgressMetrics)',
              ),
              const SizedBox(height: 12),
              Center(
                child: Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final metric in homeProgressMetrics)
                      ProgressRing(
                        percent: metric.percent,
                        color: metric.colorRole.resolve(colors),
                        label: metric.label,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const DashboardSectionLabel(
          label: 'WorkoutTile (homeWorkouts · tap to toggle)',
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < homeWorkouts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          WorkoutTile(
            workout: homeWorkouts[i],
            completed: _completedIndices.contains(i),
            onTap: () {
              setState(() {
                if (!_completedIndices.remove(i)) {
                  _completedIndices.add(i);
                }
              });
            },
          ),
        ],
        if (widget.motivation != null &&
            widget.motivation!.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          DashboardCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DashboardSectionLabel(
                  label: 'Unused Hero Motivation Text',
                ),
                const SizedBox(height: 6),
                Text(
                  widget.motivation!,
                  style: GymTypography.body(fontSize: 13, color: colors.text),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
