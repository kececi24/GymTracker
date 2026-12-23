import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../application/coach_models.dart';

/// Confirmation card shown above the chat composer when the logging parser
/// encounters an unmatched exercise whose canonical muscle region is known.
/// Only tapping [Yes] creates the custom exercise for the account.
class CoachExerciseConfirmationCard extends StatelessWidget {
  const CoachExerciseConfirmationCard({
    required this.entry,
    required this.accent,
    required this.onAccent,
    required this.busy,
    required this.onConfirmYes,
    required this.onChooseCandidate,
    required this.onEditDraft,
    required this.onDismiss,
    this.imperial = false,
    super.key,
  });

  final CoachLoggingDraftExercise entry;
  final Color accent;
  final Color onAccent;
  final bool busy;
  final bool imperial;
  final VoidCallback onConfirmYes;
  final ValueChanged<CoachExerciseCandidate> onChooseCandidate;
  final VoidCallback onEditDraft;
  final VoidCallback onDismiss;

  String _setSummary() {
    final sets = entry.sets ?? 0;
    final reps = entry.repetitions ?? 0;
    final load = entry.loadKg;
    if (sets <= 0 || reps <= 0) return 'Sets to review in draft';
    if (load != null) {
      return '$sets × $reps @ ${formatWeightLoad(load, imperial: imperial)}';
    }
    if (entry.missingFields.contains('units') ||
        entry.missingFields.contains('load')) {
      return '$sets × $reps · Load to review';
    }
    return '$sets × $reps · No load recorded';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      key: const Key('coach-exercise-confirmation-card'),
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: .55), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.add_circle_outline_rounded, color: accent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ADD CUSTOM EXERCISE?',
                  style: GymTypography.display(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                    color: accent,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss confirmation',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : onDismiss,
                icon: Icon(Icons.close, size: 18, color: colors.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            entry.exerciseName,
            style: GymTypography.display(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _InfoPill(
                label: 'Region: ${entry.primaryTargetLabel ?? "Unknown"}',
                accent: accent,
              ),
              _InfoPill(label: entry.category, accent: colors.muted),
              _InfoPill(label: _setSummary(), accent: colors.muted),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Adding saves this exercise to your library. You approve the workout separately.',
            style: GymTypography.body(fontSize: 11, color: colors.muted),
          ),
          if (entry.candidateMatches.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Or match an existing exercise:',
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final candidate in entry.candidateMatches)
                  ActionChip(
                    key: Key('coach-candidate-${candidate.id}'),
                    label: Text(
                      candidate.name,
                      style: GymTypography.body(
                        fontSize: 11,
                        color: colors.text,
                      ),
                    ),
                    backgroundColor: colors.fill,
                    side: BorderSide(color: colors.hairline),
                    onPressed: busy ? null : () => onChooseCandidate(candidate),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('coach-confirm-exercise-yes'),
                onPressed: busy ? null : onConfirmYes,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                ),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Yes, add exercise'),
              ),
              OutlinedButton(
                key: const Key('coach-confirm-exercise-edit'),
                onPressed: busy ? null : onEditDraft,
                child: const Text('Edit draft'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.accent});

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        label,
        style: GymTypography.body(fontSize: 11, color: accent),
      ),
    );
  }
}
