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

class WorkoutTile extends StatelessWidget {
  const WorkoutTile({
    required this.title,
    required this.subtitleParts,
    required this.badgeText,
    this.completed = true,
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final String title;
  final List<String> subtitleParts;
  final String badgeText;
  final bool completed;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final subtitleStyle = GymTypography.body(fontSize: 10, color: colors.muted);
    final stackBadge = MediaQuery.textScalerOf(context).scale(13) >= 19.5;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        badgeText,
        style: GymTypography.display(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: colors.text,
        ),
      ),
    );
    return DashboardCard(
      onTap: onTap,
      semanticLabel:
          semanticLabel ??
          '$title, ${completed ? 'completed' : 'not completed'}',
      color: completed ? colors.accent.withValues(alpha: 0.1) : colors.card,
      borderColor: completed
          ? colors.accent.withValues(alpha: 0.3)
          : colors.hairline,
      child: Column(
        children: [
          Row(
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
                      title,
                      style: GymTypography.display(
                        fontSize: 14,
                        color: completed ? colors.accent : colors.text,
                        letterSpacing: 0.3,
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (var i = 0; i < subtitleParts.length; i++) ...[
                            if (i > 0) Text(' · ', style: subtitleStyle),
                            Text(subtitleParts[i], style: subtitleStyle),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (!stackBadge) ...[const SizedBox(width: 8), badge],
            ],
          ),
          if (stackBadge) ...[
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerEnd, child: badge),
          ],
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
