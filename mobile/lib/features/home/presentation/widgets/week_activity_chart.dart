import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/week_activity.dart';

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
