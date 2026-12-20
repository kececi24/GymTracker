import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../widgets/plan_month_calendar.dart';
import '../widgets/plan_monthly_recovery_card.dart';
import '../widgets/plan_schedule_button.dart';
import '../widgets/plan_screen_layout.dart';
import '../widgets/plan_session_cards.dart';
import '../widgets/plan_styles.dart';
import '../widgets/plan_weekly_activity_card.dart';

class PlanCalendarScreen extends StatelessWidget {
  const PlanCalendarScreen({
    required this.selectedDate,
    required this.timezone,
    required this.sessions,
    required this.loading,
    required this.loadFailed,
    required this.plannedCountOn,
    required this.previewFor,
    required this.currentProgramNameFor,
    required this.onSelectDay,
    required this.onMonthChanged,
    required this.onToday,
    required this.onCloseCalendar,
    required this.onRefresh,
    required this.onSchedule,
    required this.onStart,
    required this.onMove,
    required this.onCancel,
    super.key,
  });

  final DateTime selectedDate;
  final String timezone;
  final List<ScheduledSession> sessions;
  final bool loading;
  final bool loadFailed;
  final int Function(DateTime) plannedCountOn;
  final TrainingProgram? Function(ScheduledSession) previewFor;
  final String? Function(ScheduledSession) currentProgramNameFor;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<int> onMonthChanged;
  final VoidCallback onToday;
  final VoidCallback onCloseCalendar;
  final RefreshCallback onRefresh;
  final VoidCallback onSchedule;
  final ValueChanged<ScheduledSession> onStart;
  final ValueChanged<ScheduledSession> onMove;
  final ValueChanged<ScheduledSession> onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months = [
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
    ];
    final weekday = weekdays[selectedDate.weekday - 1];
    final month = months[selectedDate.month - 1];
    return PlanScreenLayout(
      monthly: true,
      timezone: timezone,
      onToggleCalendar: onCloseCalendar,
      onRefresh: onRefresh,
      children: [
        PlanMonthCalendar(
          selectedDate: selectedDate,
          plannedCountOn: plannedCountOn,
          onSelect: onSelectDay,
          onMonthChanged: onMonthChanged,
          onToday: onToday,
        ),
        const SizedBox(height: 19),
        Row(
          children: [
            Expanded(
              child: Text(
                DateUtils.isSameDay(selectedDate, DateTime.now())
                    ? "TODAY'S SESSIONS"
                    : '$weekday $month ${selectedDate.day}',
                style: planDisplay(
                  context,
                  10,
                  color: colors.muted,
                  spacing: 1.1,
                ),
              ),
            ),
            Text(
              '${plannedCountOn(selectedDate)} planned',
              style: planBody(context, 9, color: colors.accent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (loadFailed)
          const PlanLoadError()
        else ...[
          if (sessions.isEmpty)
            const PlanMonthlyRecoveryCard()
          else
            for (final session in sessions)
              PlanSessionCard(
                session: session,
                name:
                    previewFor(session)?.name ??
                    currentProgramNameFor(session) ??
                    'Saved workout',
                monthly: true,
                onStart: onStart,
                onMove: onMove,
                onCancel: onCancel,
              ),
          const SizedBox(height: 6),
          PlanWeeklyActivityCard(
            selectedDate: selectedDate,
            plannedCountOn: plannedCountOn,
            onSelect: onSelectDay,
          ),
          const SizedBox(height: 9),
          Center(
            child: Text(
              'Scheduled sessions are saved to your account.',
              style: planBody(context, 9),
            ),
          ),
        ],
        const SizedBox(height: 14),
        PlanScheduleButton(onSchedule: onSchedule),
      ],
    );
  }
}
