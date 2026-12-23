import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import '../widgets/joint_workout_cards.dart';
import '../widgets/plan_exercise_row.dart';
import '../widgets/plan_focus_card.dart';
import '../widgets/plan_recovery_row.dart';
import '../widgets/plan_schedule_button.dart';
import '../widgets/plan_screen_layout.dart';
import '../widgets/plan_session_cards.dart';
import '../widgets/plan_styles.dart';
import '../widgets/plan_week_strip.dart';

class PlanOverviewScreen extends StatelessWidget {
  const PlanOverviewScreen({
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
    required this.onOpenCalendar,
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
  final VoidCallback onOpenCalendar;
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
    final focus = sessions.where((session) => !session.isCancelled).firstOrNull;
    final preview = focus == null ? null : previewFor(focus);
    const weekdays = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    return PlanScreenLayout(
      monthly: false,
      timezone: timezone,
      onToggleCalendar: onOpenCalendar,
      onRefresh: onRefresh,
      children: [
        PlanWeekStrip(
          selectedDate: selectedDate,
          plannedCountOn: plannedCountOn,
          onSelect: onSelectDay,
        ),
        const SizedBox(height: 18),
        if (loading)
          const SizedBox(
            height: 221,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (!loadFailed &&
            (focus != null || (workouts.isEmpty && jointInvitations.isEmpty)))
          PlanFocusCard(
            session: focus,
            preview: preview,
            onStart: onStart,
            onMove: onMove,
            onCancel: onCancel,
          ),
        if (!loading && !loadFailed && focus != null)
          ?jointPanelFor?.call(focus),
        const SizedBox(height: 25),
        Row(
          children: [
            Expanded(
              child: Text(
                DateUtils.isSameDay(selectedDate, today)
                    ? "TODAY'S PLAN"
                    : "${weekdays[selectedDate.weekday - 1]}'S PLAN",
                style: planDisplay(context, 18),
              ),
            ),
            InkWell(
              onTap: onOpenCalendar,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Center(
                  widthFactor: 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See All',
                        style: planBody(
                          context,
                          9,
                          color: colors.accent,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(Icons.arrow_forward, size: 13, color: colors.accent),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (loadFailed)
          const PlanLoadError()
        else if (sessions.isEmpty &&
            workouts.isEmpty &&
            jointInvitations.isEmpty)
          const PlanRecoveryRow()
        else ...[
          ...jointInvitations,
          if (preview != null)
            for (final (index, name) in preview.moves.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: PlanExerciseRow(
                  index: index,
                  name: name,
                  sets: preview.targetSets[index],
                  reps: preview.targetReps[index],
                  complete: focus!.isCompleted,
                ),
              ),
          for (final workout in workouts)
            PlanWorkoutHistoryCard(
              workout: workout,
              name: workoutName(workout),
            ),
          for (final session in sessions)
            if (session != focus) ...[
              PlanSessionCard(
                session: session,
                name:
                    currentProgramNameFor(session) ??
                    previewFor(session)?.name ??
                    'Saved program',
                onStart: onStart,
                onMove: onMove,
                onCancel: onCancel,
              ),
              ?jointPanelFor?.call(session),
            ],
        ],
        const SizedBox(height: 14),
        if (jointLoadFailed && !loadFailed) const JointLoadError(),
        PlanScheduleButton(onSchedule: onSchedule),
      ],
    );
  }
}
