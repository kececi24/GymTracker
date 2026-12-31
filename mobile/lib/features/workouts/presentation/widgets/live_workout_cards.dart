import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gymvia_rive.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/live_workout.dart';
import '../../domain/workout_set_validation.dart';
import '../controllers/workout_feedback.dart';
import '../controllers/workout_session_controller.dart';

const _numbers = [FontFeature.tabularFigures()];

String workoutVolumeLabel(double kg, bool imperial) =>
    '${formatWeightNumber(weightForDisplay(kg, imperial: imperial), decimals: 1)} ${volumeUnit(imperial: imperial)}';

class WorkoutMilestones extends StatelessWidget {
  const WorkoutMilestones({required this.totals, super.key});
  final WorkoutTotals totals;
  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stars = workoutMilestones(totals);
    final progress = totals.planned == 0 ? 0.0 : totals.sets / totals.planned;
    return Semantics(
      label: 'Workout milestones',
      value: '$stars of 3 stars',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(right: 9),
          child: SizedBox(
            height: 28,
            child: LayoutBuilder(
              builder: (context, c) {
                return Stack(
                  alignment: Alignment.centerLeft,
                  clipBehavior: Clip.none,
                  children: [
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                      color: colors.accent,
                      backgroundColor: colors.track,
                    ),
                    for (final (i, fraction) in [0.33, 0.66, 1.0].indexed)
                      Positioned(
                        left: c.maxWidth * fraction - 10,
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          switchInCurve: kGymViaEaseOut,
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Icon(
                            i < stars
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            key: ValueKey('milestone-$i-${i < stars}'),
                            size: 22,
                            color: i < stars ? colors.amber : colors.muted,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class LiveCoachBanner extends StatelessWidget {
  const LiveCoachBanner({
    required this.feedback,
    required this.finished,
    super.key,
  });
  final WorkoutFeedback feedback;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final rest = feedback.rest;
    final pose = finished
        ? GimoPose.celebrate
        : rest.getReady
        ? GimoPose.getReady
        : rest.phase == RestPhase.active
        ? GimoPose.rest
        : rest.phase == RestPhase.done
        ? GimoPose.thumbsUp
        : GimoPose.idle;
    final message = finished
        ? 'Session complete.'
        : rest.getReady
        ? 'Get ready for your next set.'
        : rest.phase == RestPhase.active
        ? 'Take a breath between sets.'
        : rest.phase == RestPhase.done
        ? 'Ready for the next set?'
        : 'One set at a time.';
    return GymViaCard(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          GimoMascotView(
            size: 62,
            pose: pose,
            flexSignal: feedback.flexSignal,
            heavyPrSignal: feedback.heavyPrSignal,
            semanticLabel: 'Gimo workout coach',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GIMO COACH',
                  style: TextStyle(
                    color: colors.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                Text(
                  message,
                  style: TextStyle(color: colors.text, fontSize: 14),
                ),
                if (feedback.lastWasPr)
                  const GymViaDeltaBadge(
                    label: 'PR WEIGHT!',
                    tone: GymViaBadgeTone.gold,
                    icon: Icons.emoji_events_outlined,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LiveRestPanel extends StatelessWidget {
  const LiveRestPanel({required this.session, super.key});
  final WorkoutSessionController session;
  @override
  Widget build(BuildContext context) {
    final r = session.feedback.rest;
    final phase = r.phase;
    final active = session.activeSet;
    final nextRest = active == null
        ? defaultRestSeconds
        : session.feedback.prescribedRest[session.exercises[active.$1]] ??
              defaultRestSeconds;
    final available = session.running && !session.saving && !session.finished;
    final playing = phase == RestPhase.active || phase == RestPhase.paused;
    return GymViaCard(
      highlighted: r.getReady,
      padding: const EdgeInsets.all(10),
      borderColor: r.getReady ? context.gym.amber : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RiveRestTimerCard(
            state: switch (phase) {
              RestPhase.ready => RiveRestTimerState.ready,
              RestPhase.active => RiveRestTimerState.active,
              RestPhase.paused => RiveRestTimerState.paused,
              RestPhase.done => RiveRestTimerState.done,
            },
            getReady: r.getReady,
            restartSignal: r.restartSignal,
            extendSignal: r.extendSignal,
            secondsRemaining: phase == RestPhase.ready
                ? nextRest
                : r.secondsRemaining,
            totalSeconds: phase == RestPhase.ready ? nextRest : r.totalSeconds,
          ),
          if (playing)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                IconButton(
                  key: const Key('rest-pause'),
                  tooltip: phase == RestPhase.active
                      ? 'Pause rest'
                      : 'Resume rest',
                  onPressed: available ? session.toggleRest : null,
                  icon: Icon(
                    phase == RestPhase.active
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                ),
                TextButton(
                  key: const Key('rest-extend'),
                  onPressed: available ? session.extendRest : null,
                  child: const Text('+12s'),
                ),
                TextButton(
                  key: const Key('rest-skip'),
                  onPressed: session.saving || session.finished
                      ? null
                      : session.skipRest,
                  child: const Text('Skip rest'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class LiveMoveCard extends StatelessWidget {
  const LiveMoveCard({
    required this.session,
    required this.exerciseIndex,
    required this.imperial,
    required this.onEdit,
    required this.onAdd,
    required this.onCheck,
    super.key,
  });
  final WorkoutSessionController session;
  final int exerciseIndex;
  final bool imperial;
  final ValueChanged<int> onEdit;
  final VoidCallback onAdd;
  final void Function(int, bool) onCheck;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final e = session.exercises[exerciseIndex];
    final enabled =
        !session.saving && !session.finished && !session.changingDraft;
    final active = session.activeSet;
    final prefix = 'set-$exerciseIndex';
    return GymViaCard(
      padding: const EdgeInsets.all(12),
      highlighted: active?.$1 == exerciseIndex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.name,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      e.muscles,
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (enabled)
                IconButton(
                  tooltip: 'Remove ${e.name}',
                  onPressed: () => session.removeExercise(e),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          for (final (i, set) in e.sets.indexed) ...[
            Divider(color: c.hairline),
            Row(
              children: [
                Expanded(
                  child: TactilePressable(
                    key: Key('$prefix-$i'),
                    semanticLabel: 'Edit ${e.name}, set ${i + 1}',
                    onTap: enabled ? () => onEdit(i) : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Set ${i + 1} · ${set.completed
                              ? 'Done'
                              : (active == (exerciseIndex, i))
                              ? 'Active'
                              : 'Next'}',
                          style: TextStyle(
                            color: c.text,
                            fontWeight: FontWeight.w800,
                            fontFeatures: _numbers,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                RiveSetCheckButton(
                  key: Key('$prefix-$i-check'),
                  size: 48,
                  completed: set.completed,
                  semanticLabel:
                      '${set.completed ? 'Uncheck' : 'Complete'} ${e.name}, set ${i + 1}',
                  onChanged: enabled ? (v) => onCheck(i, v) : null,
                ),
              ],
            ),
            LayoutBuilder(
              builder: (context, box) {
                final stacked =
                    box.maxWidth < 320 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.35;
                final weight = _Stepper(
                  prefix: '$prefix-$i-weight',
                  label: 'Load',
                  value: set.weight == null
                      ? 'BW'
                      : formatWeightLoad(set.weight!, imperial: imperial),
                  onLess: enabled && (set.weight ?? 0) > 0
                      ? () => _changeWeight(e, set, -1)
                      : null,
                  onMore: enabled && (set.weight ?? 0) < workoutMaxLoadKg
                      ? () => _changeWeight(e, set, 1)
                      : null,
                );
                final reps = _Stepper(
                  prefix: '$prefix-$i-reps',
                  label: 'Reps',
                  value: '${set.reps}',
                  onLess: enabled && set.reps > 1
                      ? () => session.editSet(
                          e,
                          set,
                          LiveWorkoutSet(
                            set.weight,
                            set.reps - 1,
                            completed: set.completed,
                          ),
                        )
                      : null,
                  onMore: enabled && set.reps < workoutMaxRepetitions
                      ? () => session.editSet(
                          e,
                          set,
                          LiveWorkoutSet(
                            set.weight,
                            set.reps + 1,
                            completed: set.completed,
                          ),
                        )
                      : null,
                );
                return stacked
                    ? Column(children: [weight, reps])
                    : Row(
                        children: [
                          Expanded(child: weight),
                          const SizedBox(width: 8),
                          Expanded(child: reps),
                        ],
                      );
              },
            ),
          ],
          Wrap(
            spacing: 6,
            children: [
              TextButton.icon(
                key: Key('$prefix-add'),
                onPressed: enabled ? onAdd : null,
                icon: const Icon(Icons.add),
                label: const Text('Set'),
              ),
              if (enabled && e.sets.length > 1 && e.lastIncompleteSet != null)
                TextButton.icon(
                  onPressed: () => session.removeLastIncompleteSet(e),
                  icon: const Icon(Icons.remove),
                  label: const Text('Remove set'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _changeWeight(LiveWorkoutExercise e, LiveWorkoutSet set, int sign) {
    final kg =
        (set.weight ?? 0) +
        sign * weightFromDisplay(imperial ? 5 : 2.5, imperial: imperial);
    session.editSet(
      e,
      set,
      LiveWorkoutSet(
        roundWeightToStoragePrecision(kg.clamp(0.0, workoutMaxLoadKg)),
        set.reps,
        completed: set.completed,
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.prefix,
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });
  final String prefix, label, value;
  final VoidCallback? onLess, onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    Widget control(bool more, VoidCallback? tap) => TactilePressable(
      key: Key('$prefix-${more ? 'plus' : 'minus'}'),
      onTap: tap,
      haptic: TactileHaptic.selection,
      semanticLabel: '${more ? 'Increase' : 'Decrease'} $label',
      child: SizedBox.square(
        dimension: 48,
        child: Icon(
          more ? Icons.add_rounded : Icons.remove_rounded,
          color: tap == null ? c.muted : c.accent,
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          control(false, onLess),
          Expanded(
            child: Column(
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: c.muted),
                ),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: c.text,
                    fontWeight: FontWeight.w700,
                    fontFeatures: _numbers,
                  ),
                ),
              ],
            ),
          ),
          control(true, onMore),
        ],
      ),
    );
  }
}

class WorkoutSummary extends StatelessWidget {
  const WorkoutSummary({
    super.key,
    required this.totals,
    required this.hasRecordBaseline,
    required this.imperial,
    required this.notice,
  });
  final WorkoutTotals totals;
  final bool imperial;
  final bool hasRecordBaseline;
  final String? notice;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Workout complete',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      if (notice != null) Text(notice!, textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Text(
        '${totals.sets}/${totals.planned} sets · ${workoutVolumeLabel(totals.volumeKg, imperial)}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontFeatures: _numbers),
      ),
      Text(
        hasRecordBaseline
            ? '${totals.prs} weight PR${totals.prs == 1 ? '' : 's'}'
            : 'PR history unavailable',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      GymViaDeltaBadge(
        label: '+ ${25 * totals.sets} session XP',
        tone: GymViaBadgeTone.gold,
        icon: Icons.star_rounded,
      ),
      const SizedBox(height: 4),
      const Text(
        '25 XP per completed set · session only',
        textAlign: TextAlign.center,
      ),
    ],
  );
}
