import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanWeeklyActivityCard extends StatelessWidget {
  const PlanWeeklyActivityCard({
    required this.selectedDate,
    required this.plannedCountOn,
    required this.onSelect,
    super.key,
  });

  final DateTime selectedDate;
  final int Function(DateTime) plannedCountOn;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final monday = selectedDate.subtract(
      Duration(days: selectedDate.weekday - 1),
    );
    final week = [
      for (var day = 0; day < 7; day++) monday.add(Duration(days: day)),
    ];
    final counts = [for (final date in week) plannedCountOn(date)];
    final total = counts.fold<int>(0, (sum, count) => sum + count);
    final scale = counts.fold<int>(
      1,
      (max, count) => count > max ? count : max,
    );
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: planCard(context, radius: 19),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'THIS WEEK',
                  style: planDisplay(
                    context,
                    10,
                    color: colors.muted,
                    spacing: 1.1,
                  ),
                ),
              ),
              Text(
                '$total sessions planned',
                style: planBody(
                  context,
                  9,
                  color: colors.accent,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          SizedBox(
            height: 95,
            child: Row(
              children: [
                for (final (index, date) in week.indexed)
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelect(date),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          children: [
                            Text(
                              '${counts[index]}',
                              style: planBody(
                                context,
                                8,
                                weight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) => Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: colors.fill,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    width: double.infinity,
                                    height: counts[index] == 0
                                        ? 2
                                        : constraints.maxHeight *
                                              counts[index] /
                                              scale,
                                    decoration: BoxDecoration(
                                      color: colors.accent,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'MTWTFSS'[index],
                              style: planBody(
                                context,
                                8,
                                color: DateUtils.isSameDay(date, selectedDate)
                                    ? colors.accent
                                    : colors.muted,
                                weight: DateUtils.isSameDay(date, selectedDate)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
