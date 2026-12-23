import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../widgets/onboarding_widgets.dart';

class EquipmentStepScreen extends StatelessWidget {
  const EquipmentStepScreen({
    required this.selectedEquipment,
    required this.scale,
    required this.onToggleEquipment,
    super.key,
  });

  final Set<String> selectedEquipment;
  final double scale;
  final ValueChanged<String> onToggleEquipment;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepTitle(
          eyebrow: 'Your setup',
          title: 'Available equipment',
          subtitle: 'Select everything you train with so manual and AI-assisted programs fit your space.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        Text('AVAILABLE EQUIPMENT', style: onboardingLabelStyle(context, s)),
        SizedBox(height: 8 * s),
        LayoutBuilder(
          builder: (context, constraints) {
            final singleColumn =
                constraints.maxWidth < 320 ||
                MediaQuery.textScalerOf(context).scale(12 * s) > 17 * s;
            final remaining = equipmentOptions.skip(1).toList();
            return Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: singleColumn ? null : constraints.maxWidth / 4,
                  child: _equipmentCard(context, s, equipmentOptions.first),
                ),
                SizedBox(height: 8 * s),
                if (singleColumn)
                  for (final option in remaining) ...[
                    SizedBox(
                      width: double.infinity,
                      child: _equipmentCard(context, s, option),
                    ),
                    SizedBox(height: 8 * s),
                  ]
                else
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8 * s,
                    crossAxisSpacing: 8 * s,
                    childAspectRatio: 2.0,
                    children: remaining
                        .map((option) => _equipmentCard(context, s, option))
                        .toList(),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _equipmentCard(BuildContext context, double s, ChoiceOption option) {
    final colors = context.gym;
    final active = selectedEquipment.contains(option.id);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(48, 64 * s)),
      child: SelectablePanel(
        key: ValueKey('onboarding-equip-${option.id}'),
        selected: active,
        scale: s,
        onTap: () => onToggleEquipment(option.id),
        padding: EdgeInsets.symmetric(horizontal: 11 * s, vertical: 10 * s),
        child: Row(
          children: [
            Icon(
              option.icon,
              size: 19 * s,
              color: active ? colors.accent : colors.text,
            ),
            SizedBox(width: 8 * s),
            Expanded(
              child: Text(
                option.title,
                style: GymTypography.body(
                  color: colors.text,
                  fontSize: 12 * s,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
            ),
            Icon(
              active ? Icons.check_circle : Icons.add_circle_outline,
              size: 17 * s,
              color: active ? colors.accent : colors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
