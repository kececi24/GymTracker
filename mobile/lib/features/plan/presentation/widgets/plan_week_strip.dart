import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanWeekStrip extends StatelessWidget {
  const PlanWeekStrip({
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
    final monday = selectedDate.subtract(
      Duration(days: selectedDate.weekday - 1),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var day = 0; day < 7; day++) ...[
            if (day > 0) const SizedBox(width: 8),
            _day(context, monday.add(Duration(days: day))),
          ],
        ],
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date) {
    final colors = context.gym;
    final selected = DateUtils.isSameDay(date, selectedDate);
    final count = plannedCountOn(date);
    return InkWell(
      key: Key('plan-day-${date.year}-${date.month}-${date.day}'),
      onTap: () => onSelect(date),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 87),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        margin: EdgeInsets.only(
          top: selected ? 0 : 2,
          bottom: selected ? 4 : 2,
        ),
        decoration: planCard(
          context,
          radius: 14,
          color: selected ? colors.accent : colors.card,
          border: selected
              ? colors.accent
              : count > 0
              ? colors.accent.withValues(alpha: .18)
              : colors.hairline,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][date.weekday -
                  1],
              style: planBody(
                context,
                9,
                color: selected ? Colors.white : colors.muted,
                weight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${date.day}',
              style: planDisplay(
                context,
                18,
                color: selected ? Colors.white : colors.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              [
                'JAN',
                'FEB',
                'MAR',
                'APR',
                'MAY',
                'JUN',
                'JUL',
                'AUG',
                'SEP',
                'OCT',
                'NOV',
                'DEC',
              ][date.month - 1],
              style: planBody(
                context,
                9,
                color: selected ? Colors.white : colors.muted,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
