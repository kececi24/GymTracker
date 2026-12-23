import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/set_count_label.dart';
import '../../../progress/presentation/progress_formatters.dart';
import '../../domain/shared_programs.dart';

/// Page frame shared by the public plan screens.
class SharedProgramScaffold extends StatelessWidget {
  const SharedProgramScaffold({
    required this.title,
    required this.body,
    this.footer,
    this.canPop = true,
    super.key,
  });

  final String title;
  final Widget body;
  final Widget? footer;
  final bool canPop;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return PopScope<Object?>(
      canPop: canPop,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          foregroundColor: colors.text,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            key: const Key('shared-program-back'),
            tooltip: 'Back',
            onPressed: canPop ? () => Navigator.pop(context) : null,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            title,
            style: GymTypography.display(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: body),
              if (footer != null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: colors.hairline)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: footer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A centred message with an optional action, for empty and failed states.
class SharedProgramMessage extends StatelessWidget {
  const SharedProgramMessage({
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
    child: Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: GymTypography.body(
            fontSize: 14,
            color: context.gym.muted,
            height: 1.45,
          ),
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: 12),
          SharedProgramSecondaryButton(text: actionLabel!, onTap: onAction),
        ],
      ],
    ),
  );
}

class SharedProgramSecondaryButton extends StatelessWidget {
  const SharedProgramSecondaryButton({
    required this.text,
    required this.onTap,
    super.key,
  });

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.text,
        side: BorderSide(color: colors.hairline),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: Text(
        text,
        style: GymTypography.display(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Exactly what a public plan shows: its title and exercise targets.
class SharedProgramContent extends StatelessWidget {
  const SharedProgramContent({
    required this.program,
    required this.imperial,
    super.key,
  });

  final SharedProgram program;
  final bool imperial;

  String _targets(SharedProgramExercise exercise) => [
    '${formatSetCount(exercise.targetSets)} × ${exercise.targetReps} reps',
    if (exercise.targetLoadKg case final load?)
      formatSetLoad(load, imperial: imperial),
    if (exercise.restSeconds case final rest?) '$rest s rest',
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            program.title,
            style: GymTypography.display(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final (index, exercise) in program.exercises.indexed)
          Container(
            constraints: const BoxConstraints(minHeight: 53),
            margin: const EdgeInsets.only(bottom: 7),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        style: GymTypography.display(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _targets(exercise),
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
