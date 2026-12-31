import 'package:flutter/material.dart';

import '../../../../shared/widgets/gymvia/gymvia_ui.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../workouts/domain/training_programs.dart';
import '../../domain/plan_models.dart';
import 'plan_styles.dart';

class PlanFocusCard extends StatelessWidget {
  const PlanFocusCard({
    required this.session,
    required this.preview,
    required this.onMove,
    required this.onCancel,
    required this.onStart,
    super.key,
  });

  final ScheduledSession? session;
  final TrainingProgram? preview;
  final ValueChanged<ScheduledSession> onMove;
  final ValueChanged<ScheduledSession> onCancel;
  final ValueChanged<ScheduledSession> onStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final session = this.session;
    final recovery = session == null;
    final complete = session?.isCompleted ?? false;
    final name = preview?.name ?? 'Saved workout';
    final moveCount = preview?.moves.length ?? 0;
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: kGymViaEaseOut,
      alignment: Alignment.topCenter,
      child: GymViaCard(
        key: ValueKey(recovery ? 'plan-focus-recovery' : 'plan-focus-workout'),
        highlighted: !recovery,
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 221),
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          colors.card,
                          colors.card,
                          colors.accent.withValues(alpha: .12),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -8,
                  top: 30,
                  child: Container(
                    width: 155,
                    height: 155,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colors.accent.withValues(alpha: .17),
                          blurRadius: 42,
                          spreadRadius: 15,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 24,
                  top: 67,
                  child: Transform.rotate(
                    angle: recovery ? 0 : -.24,
                    child: Icon(
                      recovery
                          ? Icons.monitor_heart_outlined
                          : Icons.fitness_center,
                      size: 88,
                      color: colors.accent.withValues(alpha: .68),
                    ),
                  ),
                ),
                if (session != null && !complete)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: PopupMenuButton<String>(
                      tooltip: 'Manage session',
                      icon: Icon(Icons.more_horiz, color: colors.muted),
                      onSelected: (action) {
                        if (action == 'move') onMove(session);
                        if (action == 'cancel') onCancel(session);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'move', child: Text('Move')),
                        PopupMenuItem(
                          value: 'cancel',
                          child: Text('Cancel session'),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, recovery ? 24 : 20, 0, 18),
                  child: SizedBox(
                    width: recovery ? 230 : 205,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: planCard(
                            context,
                            radius: 20,
                            color: colors.accent.withValues(alpha: .09),
                            border: colors.accent.withValues(alpha: .18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  recovery ? 'RECOVERY DAY' : "TODAY'S FOCUS",
                                  style: planDisplay(
                                    context,
                                    8,
                                    color: colors.accent,
                                    spacing: .6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: recovery ? 18 : 14),
                        Text(
                          recovery ? 'Rest today.\nReturn stronger.' : name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: planDisplay(context, recovery ? 30 : 27),
                        ),
                        const SizedBox(height: 11),
                        if (recovery)
                          SizedBox(
                            width: 205,
                            child: Text(
                              'Your muscles grow when training and recovery work together.',
                              style: planBody(
                                context,
                                10,
                              ).copyWith(height: 1.45),
                            ),
                          )
                        else ...[
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.local_fire_department_outlined,
                                    size: 15,
                                    color: colors.accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      moveCount == 0
                                          ? 'Workout'
                                          : '$moveCount moves',
                                      style: planBody(
                                        context,
                                        9,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    size: 15,
                                    color: colors.accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      TimeOfDay.fromDateTime(session.localStart)
                                          .format(context),
                                      style: planBody(
                                        context,
                                        9,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (!complete)
                            TactilePressable(
                              semanticLabel: 'Start workout',
                              onTap: () => onStart(session),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'START WORKOUT',
                                        style: planDisplay(
                                          context,
                                          10,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimary,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Icon(
                                      Icons.arrow_forward,
                                      size: 16,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
