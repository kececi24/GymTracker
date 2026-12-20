import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../../../core/widgets/set_count_label.dart';
import '../../domain/training_programs.dart';

class WorkoutProgramRow extends StatelessWidget {
  const WorkoutProgramRow({
    super.key,
    required this.program,
    required this.regions,
    required this.lastUsed,
    required this.showTemplates,
    required this.onPreview,
    required this.onStart,
  });

  final TrainingProgram program;
  final String regions;
  final bool lastUsed;
  final bool showTemplates;
  final VoidCallback onPreview;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final category = program.category.trim();
    final label = lastUsed
        ? 'Last used'
        : showTemplates && category.isNotEmpty && category != 'My Program'
        ? category
        : null;
    return Material(
      key: Key('program-card-${program.name}'),
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: Key('explore-${program.name}'),
              onTap: onPreview,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label != null) ...[
                      Text(
                        label,
                        style: GymTypography.display(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    Text(
                      program.name,
                      style: GymTypography.display(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    if (regions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        regions,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.text,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      programCounts(program),
                      style: GymTypography.body(
                        fontSize: 12,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              key: Key('start-program-${program.name}'),
              onPressed: onStart,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: GymModeSwitch.selectedFill(context),
                foregroundColor: Colors.white,
              ),
              child: const Text('Start'),
            ),
          ),
        ],
      ),
    );
  }
}

String programCounts(TrainingProgram program) {
  final exercises = program.moves.length;
  final totalSets = program.targetSets.fold<int>(
    0,
    (total, sets) => total + sets,
  );
  return '$exercises ${exercises == 1 ? 'exercise' : 'exercises'} · ${formatSetCount(totalSets)}';
}
