import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_card.dart';

import '../../../../core/theme/gym_theme.dart';
import 'plan_styles.dart';

class PlanMonthCalendar extends StatelessWidget {
  const PlanMonthCalendar({
    required this.selectedDate,
    required this.today,
    required this.plannedCountOn,
    required this.onSelect,
    required this.onMonthChanged,
    required this.onToday,
    super.key,
  });

  final DateTime selectedDate;
  final DateTime today;
  final int Function(DateTime) plannedCountOn;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onMonthChanged;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final days = DateUtils.getDaysInMonth(
      selectedDate.year,
      selectedDate.month,
    );
    final offset =
        DateTime.utc(selectedDate.year, selectedDate.month).weekday - 1;
    const months = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];
    return GymViaCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        children: [
          Row(
            children: [
              planIconButton(
                context,
                Icons.chevron_left,
                () => onMonthChanged(-1),
                key: const Key('calendar-previous-month'),
                tooltip: 'Previous month',
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${months[selectedDate.month - 1]} ${selectedDate.year}',
                    style: planDisplay(context, 16),
                  ),
                ),
              ),
              planIconButton(
                context,
                Icons.chevron_right,
                () => onMonthChanged(1),
                key: const Key('calendar-next-month'),
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: constraints.maxWidth.clamp(360.0, double.infinity),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 7 + offset + days,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    mainAxisExtent: 48,
                  ),
                  itemBuilder: (context, index) {
                    if (index < 7) {
                      return Center(
                        child: Text(
                          'MTWTFSS'[index],
                          style: planDisplay(context, 9, color: colors.muted),
                        ),
                      );
                    }
                    final number = index - 7 - offset + 1;
                    if (number < 1 || number > days) {
                      return const SizedBox.shrink();
                    }
                    final date = DateTime.utc(
                      selectedDate.year,
                      selectedDate.month,
                      number,
                    );
                    final planned = plannedCountOn(date) > 0;
                    final active = DateUtils.isSameDay(date, selectedDate);
                    final isToday = DateUtils.isSameDay(date, today);
                    final foreground = planned ? colors.accent : colors.muted;
                    return InkWell(
                      key: Key('calendar-day-$number'),
                      onTap: () => onSelect(date),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        decoration: BoxDecoration(
                          color: planned
                              ? colors.accent.withValues(alpha: .13)
                              : colors.fill,
                          borderRadius: BorderRadius.circular(9),
                          border: active
                              ? Border.all(color: colors.accent, width: 2)
                              : null,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              '$number',
                              style: planDisplay(
                                context,
                                11,
                                color: foreground,
                              ),
                            ),
                            if (isToday)
                              Positioned(
                                bottom: 4,
                                child: Container(
                                  width: 3,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: foreground,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _legend(context, colors.accent, 'Training day'),
                    _legend(context, colors.fill, 'Rest day'),
                  ],
                ),
                InkWell(
                  key: const Key('calendar-today'),
                  onTap: onToday,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        'Today',
                        style: planBody(
                          context,
                          9,
                          color: colors.accent,
                          weight: FontWeight.w600,
                        ),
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

  Widget _legend(BuildContext context, Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: planBody(context, 8)),
    ],
  );
}
