import 'package:flutter/material.dart';
import 'package:gymtracker/core/widgets/set_count_label.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/dashboard_components.dart';
import '../../../core/widgets/gym_mode_switch.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../../features/progress/domain/progress_models.dart';
import 'body_map_visual.dart';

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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                avatar: const Icon(
                  Icons.fitness_center_rounded,
                  size: 15,
                  color: Colors.white,
                ),
                label: Text(
                  '${formatSetCount(target.sets)} this week',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                backgroundColor: GymModeSwitch.selectedFill(context),
                side: BorderSide.none,
                labelStyle: GymTypography.display(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              _RegionStatusBadge(
                label: BodyMapVisual.statusLabel(target.status),
                color: statusColor,
              ),
            ],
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

class _RegionStatusBadge extends StatelessWidget {
  const _RegionStatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: color),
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
    );
  }
}
