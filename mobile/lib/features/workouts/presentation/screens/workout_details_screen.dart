import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../domain/training_programs.dart';
import '../widgets/shared_program_widgets.dart';
import '../widgets/workout_library_button.dart';
import '../widgets/workout_library_header.dart';
import '../widgets/workout_program_row.dart';

class WorkoutDetailsScreen extends StatelessWidget {
  const WorkoutDetailsScreen({
    super.key,
    required this.program,
    required this.scrollController,
    required this.onBack,
    required this.onStart,
    required this.onEdit,
    required this.onExercise,
    this.onSaveAsProgram,
    this.onSharePublicly,
  });

  final TrainingProgram program;
  final ScrollController scrollController;
  final VoidCallback onBack;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final ValueChanged<String> onExercise;

  /// Opens the editor to save this template as an owned program.
  final VoidCallback? onSaveAsProgram;

  /// Opens public sharing for this owned program.
  final VoidCallback? onSharePublicly;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('workout-library-screen'),
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            children: [
              WorkoutLibraryHeader(
                title: program.name,
                eyebrow: program.category,
                counts: programCounts(program),
                onBack: onBack,
                action: program.versionId == null
                    ? null
                    : TextButton(
                        onPressed: onEdit,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        child: const Text('Edit'),
                      ),
              ),
              const SizedBox(height: 16),
              _detail(context),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.background,
            border: Border(top: BorderSide(color: colors.hairline)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (program.versionId == null && onSaveAsProgram != null) ...[
                  OutlinedButton(
                    key: const Key('workout-template-save-as-program'),
                    onPressed: onSaveAsProgram,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.text,
                      side: BorderSide(color: colors.hairline),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: Text(
                      'Save as My Program',
                      style: GymTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (program.versionId != null && onSharePublicly != null) ...[
                  SharedProgramSecondaryButton(
                    key: const Key('workout-program-share-publicly'),
                    text: 'Share publicly',
                    onTap: onSharePublicly,
                  ),
                  const SizedBox(height: 8),
                ],
                WorkoutLibraryButton(text: 'Start Workout', onTap: onStart),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _detail(BuildContext context) {
    final colors = context.gym;
    final description = program.description.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (description.isNotEmpty) ...[
          Text(
            description,
            style: GymTypography.body(
              fontSize: 13,
              color: colors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          'EXERCISES',
          style: GymTypography.display(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < program.moves.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: _moveRow(context, i, program.moves[i]),
          ),
      ],
    );
  }

  Widget _moveRow(BuildContext context, int index, String move) {
    final colors = context.gym;
    return InkWell(
      onTap: () => onExercise(move),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        constraints: const BoxConstraints(minHeight: 53),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: colors.hairline),
        ),
        child: Row(
          children: [
            Text(
              '${index + 1}'.padLeft(2, '0'),
              style: GymTypography.display(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                move,
                style: GymTypography.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
            Text(
              'History',
              style: GymTypography.body(fontSize: 9, color: colors.muted),
            ),
            const SizedBox(width: 10),
            Icon(Icons.arrow_forward, size: 16, color: colors.accent),
          ],
        ),
      ),
    );
  }
}
