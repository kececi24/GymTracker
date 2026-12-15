import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/home_models.dart';

extension MuscleColorRoleTheme on MuscleColorRole {
  Color resolve(GymColors colors) => switch (this) {
    MuscleColorRole.accent => colors.accent,
    MuscleColorRole.peach => colors.peach,
    MuscleColorRole.electric => colors.electric,
    MuscleColorRole.purple => colors.purple,
    MuscleColorRole.green => colors.green,
    MuscleColorRole.amber => colors.amber,
  };
}

class DashboardCard extends StatelessWidget {
  const DashboardCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final decoration = BoxDecoration(
      color: color ?? colors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor ?? colors.hairline),
      boxShadow: Theme.of(context).brightness == Brightness.light
          ? const [
              BoxShadow(
                color: Color(0x0A101020),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ]
          : null,
    );
    final content = Padding(padding: padding, child: child);
    if (onTap == null) {
      return DecoratedBox(decoration: decoration, child: content);
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: content,
          ),
        ),
      ),
    );
  }
}

class DashboardSectionLabel extends StatelessWidget {
  const DashboardSectionLabel({required this.label, this.trailing, super.key});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label.toUpperCase(),
            style: GymTypography.display(
              fontSize: 11,
              color: context.gym.muted,
              letterSpacing: 1.6,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    required this.percent,
    required this.color,
    required this.label,
    this.size = 52,
    super.key,
  });

  final int percent;
  final Color color;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $percent percent',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _RingPainter(percent / 100, color, context.gym.hairline),
              child: Center(
                child: Text(
                  '$percent%',
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: GymTypography.body(
                fontSize: size < 50 ? 9 : 10,
                color: context.gym.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color, this.trackColor);

  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - 5) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint..color = trackColor);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      value != oldDelegate.value ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}

class WorkoutTile extends StatelessWidget {
  const WorkoutTile({
    required this.workout,
    required this.completed,
    required this.onTap,
    super.key,
  });

  final WorkoutSummary workout;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DashboardCard(
      onTap: onTap,
      semanticLabel:
          '${workout.name}, ${completed ? 'completed' : 'not completed'}',
      color: completed ? colors.accent.withValues(alpha: 0.1) : colors.card,
      borderColor: completed
          ? colors.accent.withValues(alpha: 0.3)
          : colors.hairline,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: completed ? colors.accent : colors.fill,
              borderRadius: BorderRadius.circular(10),
              boxShadow: completed
                  ? [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: 0.35),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              completed ? Icons.check_rounded : Icons.circle,
              size: completed ? 18 : 5,
              color: completed ? Colors.white : colors.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workout.name,
                  style: GymTypography.display(
                    fontSize: 14,
                    color: completed ? colors.accent : colors.text,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${workout.sets} sets · ${workout.reps} reps · ${workout.muscles}',
                  style: GymTypography.body(fontSize: 10, color: colors.muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: colors.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              workout.weight,
              style: GymTypography.display(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WeekActivityChart extends StatelessWidget {
  const WeekActivityChart({
    required this.activity,
    this.highlightIndex = 4,
    this.height = 65,
    this.showValues = false,
    this.valueLabels,
    this.labelFontSize = 10,
    this.barHorizontalMargin = 3,
    super.key,
  });

  final List<WeekActivity> activity;
  final int highlightIndex;
  final double height;
  final bool showValues;
  final List<String>? valueLabels;
  final double labelFontSize;
  final double barHorizontalMargin;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(activity.length, (index) {
          final item = activity[index];
          final isHighlighted = index == highlightIndex;
          final valueLabel =
              showValues && valueLabels != null && index < valueLabels!.length
              ? valueLabels![index]
              : null;
          return Expanded(
            child: Column(
              children: [
                if (valueLabel != null) ...[
                  Text(
                    valueLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.display(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: item.percent > 0
                          ? (isHighlighted ? colors.accent : colors.text)
                          : colors.muted.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Expanded(
                  child: Container(
                    margin: EdgeInsets.symmetric(
                      horizontal: barHorizontalMargin,
                    ),
                    decoration: BoxDecoration(
                      color: colors.fill,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: item.percent / 100,
                      widthFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: item.percent > 80
                              ? colors.accent
                              : colors.accent.withValues(
                                  alpha: item.percent > 0 ? 0.45 : 0,
                                ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  style: GymTypography.body(
                    fontSize: labelFontSize,
                    fontWeight: isHighlighted
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: isHighlighted ? colors.accent : colors.muted,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
