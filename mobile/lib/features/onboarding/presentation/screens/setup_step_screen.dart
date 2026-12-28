import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

/// Combined Experience Level + Available Equipment screen modeled on the
/// "Make it fit you." setup layout.
class SetupStepScreen extends StatelessWidget {
  const SetupStepScreen({
    required this.selectedLevel,
    required this.selectedEquipment,
    required this.scale,
    required this.onSelectLevel,
    required this.onToggleEquipment,
    super.key,
  });

  final String selectedLevel;
  final Set<String> selectedEquipment;
  final double scale;
  final ValueChanged<String> onSelectLevel;
  final ValueChanged<String> onToggleEquipment;

  static const _equipmentDisplayOrder = [
    'bodyweight',
    'full-gym',
    'dumbbells',
    'barbell-rack',
    'machines',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    final orderedEquipment = _equipmentDisplayOrder
        .map(equipmentOptionById)
        .nonNulls
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Your setup',
          title: 'Make it fit you.',
          subtitle:
              'We’ll match your first session to your level and equipment.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        Text(
          'Experience level',
          style: GymTypography.body(
            color: palette.text,
            fontSize: 15 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 10 * s),
        ...experienceLevels.map(
          (option) => Padding(
            padding: EdgeInsets.only(bottom: 9 * s),
            child: ChoiceCard(
              key: ValueKey('onboarding-level-${option.id}'),
              option: option,
              selected: selectedLevel == option.id,
              scale: s,
              onTap: () => onSelectLevel(option.id),
            ),
          ),
        ),
        SizedBox(height: 12 * s),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12 * s,
            runSpacing: 4 * s,
            children: [
              Text(
                'What can you use?',
                style: GymTypography.body(
                  color: palette.text,
                  fontSize: 15 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Select all that apply',
                style: GymTypography.body(
                  color: palette.muted,
                  fontSize: 12 * s,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10 * s),
        Wrap(
          spacing: 8 * s,
          runSpacing: 8 * s,
          children: [
            for (final option in orderedEquipment)
              _EquipmentChip(
                option: option,
                selected: selectedEquipment.contains(option.id),
                scale: s,
                onTap: () => onToggleEquipment(option.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _EquipmentChip extends StatelessWidget {
  const _EquipmentChip({
    required this.option,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final ChoiceOption option;
  final bool selected;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('onboarding-equip-${option.id}'),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(13 * s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 48),
            padding: EdgeInsets.symmetric(horizontal: 15 * s, vertical: 11 * s),
            decoration: BoxDecoration(
              color: selected ? palette.accentTint : palette.card,
              borderRadius: BorderRadius.circular(13 * s),
              border: Border.all(
                color: selected ? palette.accentBorder : palette.border,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_rounded,
                    size: 16 * s,
                    color: palette.accent,
                  ),
                  SizedBox(width: 6 * s),
                ],
                Flexible(
                  child: Text(
                    option.title,
                    style: GymTypography.body(
                      color: palette.text,
                      fontSize: 13.5 * s,
                      fontWeight: FontWeight.w700,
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
