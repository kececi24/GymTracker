import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

/// Combined Age + Sex opening step: a tactile vertical scrollable age wheel
/// paired with two clean Man / Woman buttons (no MuscleMap).
class AgeAndSexStepScreen extends StatefulWidget {
  const AgeAndSexStepScreen({
    required this.age,
    required this.sex,
    required this.scale,
    required this.onAgeChanged,
    required this.onSelectSex,
    super.key,
  });

  static const int minAge = 16;
  static const int maxAge = 80;

  final int age;
  final String sex;
  final double scale;
  final ValueChanged<int> onAgeChanged;
  final ValueChanged<String> onSelectSex;

  @override
  State<AgeAndSexStepScreen> createState() => _AgeAndSexStepScreenState();
}

class _AgeAndSexStepScreenState extends State<AgeAndSexStepScreen> {
  late final FixedExtentScrollController _wheelController;

  int get _clampedAge =>
      widget.age.clamp(AgeAndSexStepScreen.minAge, AgeAndSexStepScreen.maxAge);

  @override
  void initState() {
    super.initState();
    _wheelController = FixedExtentScrollController(
      initialItem: _clampedAge - AgeAndSexStepScreen.minAge,
    );
  }

  @override
  void didUpdateWidget(covariant AgeAndSexStepScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.age != widget.age && _wheelController.hasClients) {
      final targetIndex = _clampedAge - AgeAndSexStepScreen.minAge;
      if (_wheelController.selectedItem != targetIndex) {
        _wheelController.jumpToItem(targetIndex);
      }
    }
  }

  @override
  void dispose() {
    _wheelController.dispose();
    super.dispose();
  }

  void _stepAge(int delta) {
    final next = (_clampedAge + delta).clamp(
      AgeAndSexStepScreen.minAge,
      AgeAndSexStepScreen.maxAge,
    );
    if (next == _clampedAge) return;
    HapticFeedback.selectionClick();
    widget.onAgeChanged(next);
    if (_wheelController.hasClients) {
      _wheelController.animateToItem(
        next - AgeAndSexStepScreen.minAge,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = widget.scale;
    final ageCount =
        (AgeAndSexStepScreen.maxAge - AgeAndSexStepScreen.minAge) + 1;
    final itemExtent = 46.0 * s;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Before you start',
          title: 'How old are you?',
          subtitle: 'You must be at least 16 to use GymVia.',
          scale: s,
        ),
        SizedBox(height: 22 * s),
        Text(
          'Your age',
          style: GymTypography.body(
            color: palette.text,
            fontSize: 15 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 10 * s),
        Semantics(
          label: 'Age selector',
          value: '$_clampedAge years old',
          increasedValue: _clampedAge < AgeAndSexStepScreen.maxAge
              ? '${_clampedAge + 1} years old'
              : null,
          decreasedValue: _clampedAge > AgeAndSexStepScreen.minAge
              ? '${_clampedAge - 1} years old'
              : null,
          onIncrease: _clampedAge < AgeAndSexStepScreen.maxAge
              ? () => _stepAge(1)
              : null,
          onDecrease: _clampedAge > AgeAndSexStepScreen.minAge
              ? () => _stepAge(-1)
              : null,
          child: Container(
            key: const ValueKey('onboarding-age-wheel'),
            height: 146 * s,
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(16 * s),
              border: Border.all(color: palette.accentBorder, width: 1.4),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15 * s),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center highlight band
                  IgnorePointer(
                    child: Container(
                      height: itemExtent,
                      margin: EdgeInsets.symmetric(horizontal: 10 * s),
                      decoration: BoxDecoration(
                        color: palette.accentTint,
                        borderRadius: BorderRadius.circular(11 * s),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ListWheelScrollView.useDelegate(
                          controller: _wheelController,
                          itemExtent: itemExtent,
                          diameterRatio: 1.6,
                          perspective: 0.003,
                          squeeze: 1.08,
                          physics: const FixedExtentScrollPhysics(),
                          onSelectedItemChanged: (index) {
                            final nextAge = AgeAndSexStepScreen.minAge + index;
                            if (nextAge != widget.age) {
                              HapticFeedback.selectionClick();
                              widget.onAgeChanged(nextAge);
                            }
                          },
                          childDelegate: ListWheelChildBuilderDelegate(
                            childCount: ageCount,
                            builder: (context, index) {
                              final value = AgeAndSexStepScreen.minAge + index;
                              final isSelected = value == _clampedAge;
                              return Padding(
                                padding: EdgeInsets.only(left: 22 * s),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '$value',
                                    style:
                                        GymTypography.body(
                                          color: isSelected
                                              ? palette.text
                                              : palette.muted.withValues(
                                                  alpha: 0.45,
                                                ),
                                          fontSize: (isSelected ? 32 : 20) * s,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ).copyWith(
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: Padding(
                          padding: EdgeInsets.only(right: 22 * s),
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.35,
                            child: Text(
                              'years old',
                              style: GymTypography.body(
                                color: palette.muted,
                                fontSize: 15 * s,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Top and bottom gradient fades to invite vertical scrolling
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 36 * s,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              palette.card,
                              palette.card.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 36 * s,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              palette.card,
                              palette.card.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 20 * s),
        Text(
          'Sex',
          style: GymTypography.body(
            color: palette.text,
            fontSize: 15 * s,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 10 * s),
        Row(
          children: [
            Expanded(
              child: _SexOptionButton(
                buttonKey: const ValueKey('onboarding-sex-male'),
                label: 'Man',
                icon: Icons.male_rounded,
                selected: widget.sex == 'male',
                scale: s,
                onTap: () => widget.onSelectSex('male'),
              ),
            ),
            SizedBox(width: 10 * s),
            Expanded(
              child: _SexOptionButton(
                buttonKey: const ValueKey('onboarding-sex-female'),
                label: 'Woman',
                icon: Icons.female_rounded,
                selected: widget.sex == 'female',
                scale: s,
                onTap: () => widget.onSelectSex('female'),
              ),
            ),
          ],
        ),
        SizedBox(height: 16 * s),
        OnboardingInfoBanner(
          icon: Icons.verified_user_outlined,
          text: 'Your age helps GymVia check eligibility. You can update it in your profile.',
          bordered: true,
          accentIcon: true,
          scale: s,
        ),
      ],
    );
  }
}

class _SexOptionButton extends StatelessWidget {
  const _SexOptionButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final bool selected;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    return SelectablePanel(
      key: buttonKey,
      selected: selected,
      onTap: onTap,
      scale: s,
      padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 15 * s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 20 * s,
            color: selected ? palette.accent : palette.muted,
          ),
          SizedBox(width: 8 * s),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(
                color: palette.text,
                fontSize: 15 * s,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (selected) ...[
            SizedBox(width: 6 * s),
            Icon(Icons.check_circle, size: 17 * s, color: palette.accent),
          ],
        ],
      ),
    );
  }
}
