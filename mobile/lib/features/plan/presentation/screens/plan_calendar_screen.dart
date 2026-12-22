import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../widgets/joint_workout_cards.dart';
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
    required this.today,
    required this.timezone,
    required this.sessions,
    required this.workouts,
    required this.workoutName,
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
    this.jointPanelFor,
    this.jointInvitations = const [],
    this.jointLoadFailed = false,
    super.key,
  });

  final DateTime selectedDate;
  final DateTime today;
  final String timezone;
  final List<ScheduledSession> sessions;
  final List<PlanWorkout> workouts;
  final String Function(PlanWorkout) workoutName;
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

  /// Shows who is invited below each of the user's sessions.
  final Widget Function(ScheduledSession)? jointPanelFor;

  /// Sessions other people invited the user to on this day.
  final List<Widget> jointInvitations;
  final bool jointLoadFailed;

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
          today: today,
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
                DateUtils.isSameDay(selectedDate, today)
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
              '${sessions.where((session) => !session.isCancelled && !session.isCompleted).length} planned',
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
          ...jointInvitations,
          if (sessions.isEmpty && workouts.isEmpty && jointInvitations.isEmpty)
            const PlanMonthlyRecoveryCard()
          else
            for (final session in sessions) ...[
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
              ?jointPanelFor?.call(session),
            ],
          for (final workout in workouts)
            PlanWorkoutHistoryCard(
              workout: workout,
              name: workoutName(workout),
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
        if (jointLoadFailed && !loadFailed) const JointLoadError(),
        PlanScheduleButton(onSchedule: onSchedule),
      ],
    );
  }
}
