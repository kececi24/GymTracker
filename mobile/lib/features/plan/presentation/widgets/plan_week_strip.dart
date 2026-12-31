import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/tactile_pressable.dart';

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
    DateTime dateFor(int offset) {
      final day = selectedDate.day - selectedDate.weekday + 1 + offset;
      return selectedDate.isUtc
          ? DateTime.utc(selectedDate.year, selectedDate.month, day)
          : DateTime(selectedDate.year, selectedDate.month, day);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var day = 0; day < 7; day++) ...[
            if (day > 0) const SizedBox(width: 8),
            _day(context, dateFor(day)),
          ],
        ],
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date) {
    final colors = context.gym;
    final selected = DateUtils.isSameDay(date, selectedDate);
    final count = plannedCountOn(date);
    final ink = Theme.of(context).colorScheme.onPrimary;
    return Semantics(
      selected: selected,
      child: TactilePressable(
        haptic: TactileHaptic.selection,
        semanticLabel:
            '${MaterialLocalizations.of(context).formatFullDate(date)}, $count planned',
        key: Key('plan-day-${date.year}-${date.month}-${date.day}'),
        onTap: () => onSelect(date),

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
                  color: selected ? ink : colors.muted,
                  weight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${date.day}',
                style: planDisplay(
                  context,
                  18,
                  color: selected ? ink : colors.text,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                key: ValueKey(
                  'plan-dot-${date.year}-${date.month}-${date.day}',
                ),
                height: 5,
                width: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: count == 0
                      ? Colors.transparent
                      : selected
                      ? ink
                      : colors.accent,
                ),
              ),
              const SizedBox(height: 2),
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
                  color: selected ? ink : colors.muted,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
