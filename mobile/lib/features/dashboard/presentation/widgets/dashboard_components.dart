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

class MetricBadge extends StatelessWidget {
  const MetricBadge({required this.value, required this.unit, super.key});

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.chip,
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GymTypography.display(fontSize: 13, color: colors.text),
          ),
          Text(
            unit,
            style: GymTypography.body(fontSize: 10, color: colors.muted),
          ),
        ],
      ),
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

class RadarChart extends StatelessWidget {
  const RadarChart({
    required this.data,
    this.size = 148,
    this.radiusFraction = .38,
    super.key,
  });

  final List<MuscleFocusValue> data;
  final double size;
  final double radiusFraction;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Semantics(
      image: true,
      label: 'Muscle volume radar chart',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RadarPainter(data, colors, radiusFraction),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.data, this.colors, this.radiusFraction);

  final List<MuscleFocusValue> data;
  final GymColors colors;
  final double radiusFraction;

  Offset _point(Size size, int index, double fraction) {
    final angle = math.pi * 2 * index / data.length - math.pi / 2;
    final radius = size.shortestSide * radiusFraction * fraction;
    return size.center(Offset.zero) +
        Offset(math.cos(angle) * radius, math.sin(angle) * radius);
  }

  Path _polygon(Size size, double fraction) {
    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final point = _point(size, i, fraction);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final line = Paint()
      ..color = colors.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var level = 1; level <= 4; level++) {
      canvas.drawPath(_polygon(size, level / 4), line);
    }
    final spoke = Paint()
      ..color = colors.text.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var i = 0; i < data.length; i++) {
      canvas.drawLine(size.center(Offset.zero), _point(size, i, 1), spoke);
    }
    final isEmpty = data.every((item) => item.value == 0);
    final dataPath = Path();
    for (var i = 0; i < data.length; i++) {
      final point = _point(size, i, data[i].value / 100);
      i == 0
          ? dataPath.moveTo(point.dx, point.dy)
          : dataPath.lineTo(point.dx, point.dy);
    }
    dataPath.close();
    if (!isEmpty) {
      canvas.drawPath(
        dataPath,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colors.accent.withValues(alpha: 0.35),
              colors.accent.withValues(alpha: 0.05),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        dataPath,
        Paint()
          ..color = colors.accent.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        dataPath,
        Paint()
          ..color = colors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    } else {
      canvas.drawCircle(
        size.center(Offset.zero),
        math.max(2.5, size.shortestSide * 0.009),
        Paint()..color = colors.accent,
      );
    }
    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      if (!isEmpty) {
        final point = _point(size, i, item.value / 100);
        final dotColor = item.colorRole.resolve(colors);
        final dotRadius = math.max(2.5, size.shortestSide * 0.009);
        canvas.drawCircle(
          point,
          dotRadius + 2,
          Paint()
            ..color = dotColor.withValues(alpha: 0.65)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawCircle(point, dotRadius, Paint()..color = dotColor);
      }
      final labelPoint = _point(size, i, 1.28);
      final painter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: GymTypography.display(
            fontSize: math.max(8, size.shortestSide * 0.032),
            color: item.value >= 80
                ? item.colorRole.resolve(colors)
                : colors.muted,
            fontWeight: FontWeight.w600,
            letterSpacing: size.shortestSide * 0.00128,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelX = labelPoint.dx < size.width / 2 - 2
          ? labelPoint.dx - painter.width
          : labelPoint.dx > size.width / 2 + 2
          ? labelPoint.dx
          : labelPoint.dx - painter.width / 2;
      painter.paint(
        canvas,
        Offset(labelX, labelPoint.dy + 3 - painter.height * 0.8),
      );
    }
    final center = TextPainter(
      text: TextSpan(
        text: 'VOLUME',
        style: GymTypography.display(
          fontSize: math.max(7, size.shortestSide * 0.026),
          color: colors.radarLabel,
          letterSpacing: 0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    center.paint(
      canvas,
      size.center(Offset(-center.width / 2, isEmpty ? 8 : -center.height / 2)),
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      data != oldDelegate.data ||
      colors != oldDelegate.colors ||
      radiusFraction != oldDelegate.radiusFraction;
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
  const WeekActivityChart({required this.activity, super.key});

  final List<WeekActivity> activity;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SizedBox(
      height: 65,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(activity.length, (index) {
          final item = activity[index];
          return Expanded(
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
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
                    fontSize: 10,
                    color: index == 4 ? colors.accent : colors.muted,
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

class MorphSlider extends StatelessWidget {
  const MorphSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    super.key,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: GymTypography.body(fontSize: 11, color: colors.muted),
              ),
            ),
            Text(
              '${value.round()} cm',
              style: GymTypography.body(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ],
        ),
        Slider(
          key: Key('morph-${label.toLowerCase().replaceAll(' ', '-')}'),
          value: value,
          min: min,
          max: max,
          divisions: (max - min).round(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
