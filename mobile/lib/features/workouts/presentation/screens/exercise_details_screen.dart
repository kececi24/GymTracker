import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/gym_mode_switch.dart';
import '../../domain/exercise_illustrations.dart';
import '../widgets/exercise_illustration_panel.dart';

class ExerciseDetailsScreen extends StatelessWidget {
  const ExerciseDetailsScreen({
    required this.exercise,
    this.canAdd = false,
    super.key,
  });

  final Map<String, dynamic> exercise;
  final bool canAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final name = exercise['name'] as String;
    final illustration = exerciseIllustrations[exercise['id']];
    final target = exercise['primaryTarget'] as Map?;
    final steps = (exercise['instructions'] as List? ?? const [])
        .whereType<String>()
        .map((step) => step.trim())
        .where((step) => step.isNotEmpty)
        .toList();
    final properties =
        [
              target?['label'] ?? exercise['primaryMuscleGroup'],
              exercise['defaultEquipment'],
              exercise['difficulty'],
            ]
            .whereType<String>()
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        foregroundColor: colors.text,
        surfaceTintColor: Colors.transparent,
        title: Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.display(fontSize: 22, color: colors.text),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            if (properties.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final property in properties)
                    Chip(
                      label: Text(property),
                      backgroundColor: colors.card,
                      side: BorderSide(color: colors.hairline),
                      labelStyle: GymTypography.display(
                        fontSize: 11,
                        color: colors.text,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (illustration != null) ...[
              ExerciseIllustrationPanel(
                exerciseName: name,
                illustration: illustration,
              ),
              const SizedBox(height: 12),
            ],
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Instructions',
                        style: GymTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (steps.isEmpty)
                      Text(
                        'Instructions are unavailable for this exercise.',
                        style: GymTypography.body(color: colors.muted),
                      ),
                    for (final (index, step) in steps.indexed) ...[
                      if (index > 0)
                        Divider(height: 24, color: colors.hairline),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            constraints: const BoxConstraints(minWidth: 26),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${index + 1}',
                              textAlign: TextAlign.center,
                              style: GymTypography.display(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              step,
                              style: GymTypography.body(
                                fontSize: 14,
                                height: 1.45,
                                color: colors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: canAdd
          ? SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: GymModeSwitch.selectedFill(context),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 52),
                ),
                child: Text(
                  'Add Exercise',
                  style: GymTypography.display(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
