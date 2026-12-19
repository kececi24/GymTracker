import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../../core/widgets/muscle_map.dart';

import 'package:gymtracker/core/widgets/set_count_label.dart';

import '../../../progress/domain/progress_models.dart';
import 'body_map_visual.dart';
import 'dashboard_components.dart';

class TargetRegionSummaryCard extends StatelessWidget {
  const TargetRegionSummaryCard({
    required this.target,
    this.gender = BodyGender.male,
    super.key,
  });

  final BodyMapGroup target;
  final BodyGender gender;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final statusColor = BodyMapVisual.colorFor(target.status);
    return DashboardCard(
      key: const Key('target-region-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DashboardSectionLabel(label: 'Muscle region'),
          const SizedBox(height: 10),
          if (BodyMapVisual.pathsByTarget[target.targetId]?.isNotEmpty ??
              false) ...[
            Center(
              child: TargetRegionBodyPreview(target: target, gender: gender),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            target.label,
            style: GymTypography.display(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _RegionBadge(
                  maxWidth: constraints.maxWidth,
                  icon: Icons.fitness_center_rounded,
                  label: '${formatSetCount(target.sets)} this week',
                  color: colors.accent,
                ),
                _RegionBadge(
                  maxWidth: constraints.maxWidth,
                  icon: Icons.circle,
                  label: BodyMapVisual.statusLabel(target.status),
                  color: statusColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TargetRegionBodyPreview extends StatelessWidget {
  const TargetRegionBodyPreview({
    required this.target,
    this.gender = BodyGender.male,
    super.key,
  });

  final BodyMapGroup target;
  final BodyGender gender;

  @override
  Widget build(BuildContext context) {
    final targetId = target.targetId;
    final paths = BodyMapVisual.pathsByTarget[targetId] ?? const <String>[];
    final isLowerBody =
        targetId == 'leg' || targetId == 'calf' || targetId == 'hips';
    final side = switch (targetId) {
      'trapezius' || 'back-wing' || 'erector-spinae' || 'hips' => BodySide.back,
      _ => BodySide.front,
    };
    return Semantics(
      label: '${target.label} highlighted on body diagram',
      image: true,
      child: ExcludeSemantics(
        child: ClipRect(
          child: Align(
            alignment: isLowerBody
                ? Alignment.bottomCenter
                : Alignment.topCenter,
            heightFactor: 0.53,
            child: SizedBox(
              width: 150,
              child: MuscleMap(
                key: const Key('target-region-body-preview'),
                setsBySlug: const {},
                gender: gender,
                side: side,
                tightBounds: true,
                zeroColor: BodyMapVisual.neutralFor(
                  Theme.of(context).brightness,
                ),
                colorsBySlug: {
                  for (final path in paths) path: BodyMapVisual.red,
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RegionBadge extends StatelessWidget {
  const _RegionBadge({
    required this.maxWidth,
    required this.icon,
    required this.label,
    required this.color,
  });

  final double maxWidth;
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: icon == Icons.circle ? 8 : 15, color: color),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TargetExerciseCard extends StatelessWidget {
  const TargetExerciseCard({
    required this.exercise,
    required this.onTap,
    super.key,
  });

  final Map<String, dynamic> exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final name = exercise['name'] as String? ?? 'Exercise';
    final equipment = exercise['defaultEquipment'] as String?;
    return DashboardCard(
      key: Key('target-exercise-${exercise['id'] ?? name}'),
      onTap: onTap,
      semanticLabel: 'Open $name details',
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.fitness_center_rounded, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.display(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                if (equipment != null && equipment.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    equipment,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      fontSize: 11,
                      color: colors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: colors.muted),
        ],
      ),
    );
  }
}
