import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';

class WorkoutLibraryHeader extends StatelessWidget {
  const WorkoutLibraryHeader({
    super.key,
    required this.title,
    required this.eyebrow,
    required this.onBack,
    this.action,
    this.counts,
  });

  final String title;
  final String eyebrow;
  final VoidCallback onBack;
  final Widget? action;
  final String? counts;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final header = Row(
      children: [
        Semantics(
          button: true,
          container: true,
          excludeSemantics: true,
          label: 'Back to workouts',
          child: InkWell(
            key: const Key('library-back'),
            onTap: onBack,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.card,
                border: Border.all(color: colors.text.withValues(alpha: .12)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.arrow_back, size: 18, color: colors.text),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: GymTypography.display(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: colors.accent,
                  letterSpacing: 1.44,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.display(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                  height: 1,
                ),
              ),
              if (counts != null) ...[
                const SizedBox(height: 6),
                Text(
                  counts!,
                  style: GymTypography.body(fontSize: 13, color: colors.text),
                ),
              ],
            ],
          ),
        ),
        ?action,
      ],
    );
    if (counts == null) return header;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.accent.withValues(alpha: .08),
          colors.card,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.accent.withValues(alpha: .22)),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: header),
    );
  }
}
