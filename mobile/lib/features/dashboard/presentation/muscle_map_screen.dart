import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../domain/home_models.dart';
import 'widgets/dashboard_components.dart';

/// Expanded weekly radar view, matching the dashboard's React reference.
class MuscleMapScreen extends StatelessWidget {
  const MuscleMapScreen({
    required this.onBack,
    required this.values,
    this.periodLabel = 'THIS WEEK',
    this.backLabel = 'Back to home',
    this.showSummary = true,
    this.statusMessage,
    super.key,
  });

  final VoidCallback onBack;
  final List<MuscleFocusValue> values;
  final String periodLabel;
  final String backLabel;
  final bool showSummary;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return LayoutBuilder(
      builder: (context, constraints) {
        final chartSize = math.min(342.0, constraints.maxWidth - 28);
        final stageHeight = statusMessage == null
            ? math.max(610.0, constraints.maxHeight - 58)
            : math.max(510.0, constraints.maxHeight - 118);
        return DecoratedBox(
          decoration: BoxDecoration(color: colors.background),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.08),
                      radius: 0.72,
                      colors: [
                        colors.accent.withValues(alpha: 0.12),
                        colors.accent.withValues(alpha: 0),
                      ],
                      stops: const [0, 1],
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                key: const Key('muscle-map-screen'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 18, 14, 108),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: backLabel,
                            child: InkWell(
                              key: const Key('muscle-map-back'),
                              onTap: onBack,
                              borderRadius: BorderRadius.circular(13),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: colors.fill,
                                  border: Border.all(
                                    color: colors.hairline.withValues(
                                      alpha: math.min(
                                        colors.hairline.a * 1.8,
                                        1,
                                      ),
                                    ),
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  Icons.chevron_left,
                                  size: 25,
                                  color: colors.text,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  periodLabel,
                                  style: GymTypography.display(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: colors.accent,
                                    height: 1,
                                    letterSpacing: 1.26,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'MUSCLE MAP',
                                  style: GymTypography.display(
                                    fontSize: constraints.maxWidth <= 340
                                        ? 22
                                        : 24,
                                    fontWeight: FontWeight.w700,
                                    color: colors.text,
                                    height: 1,
                                    letterSpacing: 0.48,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: stageHeight,
                        child: Center(
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 260,
                                height: 260,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.accent.withValues(
                                      alpha: 0.10,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.accent.withValues(
                                        alpha: 0.12,
                                      ),
                                      blurRadius: 80,
                                    ),
                                  ],
                                  gradient: RadialGradient(
                                    colors: [
                                      colors.accent.withValues(alpha: 0.06),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                              RadarChart(data: values, size: chartSize),
                            ],
                          ),
                        ),
                      ),
                      if (showSummary && values.isEmpty)
                        Text(
                          'Could not load muscle focus.',
                          style: TextStyle(color: colors.muted),
                        )
                      else if (showSummary &&
                          values.every((item) => item.sets == 0))
                        Text(
                          'No sets logged this week.',
                          style: TextStyle(color: colors.muted),
                        )
                      else if (showSummary)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final item in values)
                              Chip(
                                label: Text(
                                  '${item.label} · ${item.sets} sets',
                                ),
                              ),
                          ],
                        ),
                      if (statusMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            statusMessage!,
                            textAlign: TextAlign.center,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: colors.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
