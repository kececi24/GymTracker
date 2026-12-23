import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';

BoxDecoration onboardingCardDecoration(
  BuildContext context, {
  required double radius,
  double scale = 1.0,
}) => BoxDecoration(
  color: context.gym.card,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: context.gym.hairline),
  boxShadow: Theme.of(context).brightness == Brightness.light
      ? [
          BoxShadow(
            color: const Color(0xFF101020).withValues(alpha: .04),
            blurRadius: 22 * scale,
            offset: Offset(0, 8 * scale),
          ),
        ]
      : null,
);

TextStyle onboardingLabelStyle(BuildContext context, double scale) =>
    GymTypography.display(
      color: context.gym.muted,
      fontSize: 10.5 * scale,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1 * scale,
    );

class StepTitle extends StatelessWidget {
  const StepTitle({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.centered = false,
    this.scale = 1.0,
    this.eyebrowFontSize = 11,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final bool centered;
  final double scale;
  final double eyebrowFontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          textAlign: centered ? TextAlign.center : null,
          style: GymTypography.display(
            color: colors.accent,
            fontSize: eyebrowFontSize * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.1 * scale,
          ),
        ),
        SizedBox(height: 7 * scale),
        Text(
          title.toUpperCase(),
          textAlign: centered ? TextAlign.center : null,
          style: GymTypography.display(
            color: colors.text,
            fontSize: 31 * scale,
            fontWeight: FontWeight.w700,
            height: 1.05,
            letterSpacing: -.5 * scale,
          ),
        ),
        SizedBox(height: 9 * scale),
        Text(
          subtitle,
          textAlign: centered ? TextAlign.center : null,
          style: GymTypography.body(
            color: colors.muted,
            fontSize: 13 * scale,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class SelectablePanel extends StatelessWidget {
  const SelectablePanel({
    required this.selected,
    required this.onTap,
    required this.child,
    this.padding,
    this.scale = 1.0,
    super.key,
  });

  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets? padding;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16 * scale),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: padding ?? EdgeInsets.all(14 * scale),
            decoration: BoxDecoration(
              color: selected
                  ? colors.accent.withValues(alpha: .075)
                  : colors.card,
              borderRadius: BorderRadius.circular(16 * scale),
              border: Border.all(
                color: selected ? colors.accent : colors.hairline,
                width: selected ? 1.4 * scale : 1 * scale,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    required this.option,
    required this.selected,
    required this.onTap,
    this.scale = 1.0,
    super.key,
  });

  final ChoiceOption option;
  final bool selected;
  final VoidCallback onTap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return SelectablePanel(
      selected: selected,
      onTap: onTap,
      scale: scale,
      padding: EdgeInsets.all(13 * scale),
      child: Row(
        children: [
          Container(
            width: 46 * scale,
            height: 46 * scale,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? colors.accent.withValues(alpha: .13)
                  : colors.fill,
              borderRadius: BorderRadius.circular(14 * scale),
            ),
            child: Icon(
              option.icon,
              color: selected ? colors.accent : colors.text,
              size: 22 * scale,
            ),
          ),
          SizedBox(width: 12 * scale),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.title,
                  style: GymTypography.body(
                    color: colors.text,
                    fontSize: 14 * scale,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (option.description.isNotEmpty) ...[
                  SizedBox(height: 2 * scale),
                  Text(
                    option.description,
                    style: GymTypography.body(
                      color: colors.muted,
                      fontSize: 11 * scale,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 7 * scale),
          Container(
            width: 21 * scale,
            height: 21 * scale,
            padding: EdgeInsets.all(4 * scale),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? colors.accent : colors.muted,
              ),
            ),
            child: selected
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.accent,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class MeasurementCard extends StatelessWidget {
  const MeasurementCard({
    required this.label,
    required this.child,
    this.trailing,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final Widget child;
  final Widget? trailing;
  final double scale;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(15 * scale),
    decoration: onboardingCardDecoration(
      context,
      radius: 18 * scale,
      scale: scale,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: onboardingLabelStyle(context, scale),
              ),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: 12 * scale),
        child,
      ],
    ),
  );
}

class InlineUnitToggle extends StatelessWidget {
  const InlineUnitToggle({
    required this.values,
    required this.selected,
    required this.onSelected,
    this.scale = 1.0,
    super.key,
  });

  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelected;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.all(2 * scale),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(10 * scale),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: values.map((value) {
          final active = selected == value;
          return Semantics(
            button: true,
            selected: active,
            child: InkWell(
              onTap: () => onSelected(value),
              borderRadius: BorderRadius.circular(8 * scale),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: 10 * scale,
                  vertical: 5 * scale,
                ),
                decoration: BoxDecoration(
                  color: active ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(8 * scale),
                ),
                child: Text(
                  value.toUpperCase(),
                  style: GymTypography.display(
                    color: active ? Colors.white : colors.muted,
                    fontSize: 10 * scale,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6 * scale,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class StepperValue extends StatelessWidget {
  const StepperValue({
    required this.value,
    required this.unit,
    required this.onMinus,
    required this.onPlus,
    this.scale = 1.0,
    super.key,
  });

  final String value;
  final String unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Row(
      children: [
        _roundButton(context, Icons.remove, 'Decrease $unit', onMinus, scale),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: value,
                children: [
                  TextSpan(
                    text: ' $unit',
                    style: GymTypography.body(
                      color: colors.muted,
                      fontSize: 14 * scale,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: GymTypography.display(
                color: colors.accent,
                fontSize: 37 * scale,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        _roundButton(context, Icons.add, 'Increase $unit', onPlus, scale),
      ],
    );
  }

  Widget _roundButton(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
    double scale,
  ) {
    final colors = context.gym;
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      style: IconButton.styleFrom(
        backgroundColor: colors.fill,
        foregroundColor: colors.accent,
        side: BorderSide(color: colors.hairline),
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon, size: 20 * scale),
    );
  }
}

class SummaryStat extends StatelessWidget {
  const SummaryStat({
    required this.label,
    required this.value,
    required this.unit,
    required this.onTap,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final String value;
  final String unit;
  final VoidCallback onTap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Semantics(
      button: true,
      label: 'Edit $label, $value $unit',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15 * scale),
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: 12 * scale,
            horizontal: 7 * scale,
          ),
          decoration: onboardingCardDecoration(
            context,
            radius: 15 * scale,
            scale: scale,
          ),
          child: Column(
            children: [
              Text(
                label.toUpperCase(),
                style: onboardingLabelStyle(
                  context,
                  scale,
                ).copyWith(fontSize: 8.5 * scale),
              ),
              SizedBox(height: 2 * scale),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: GymTypography.display(
                    color: colors.accent,
                    fontSize: 23 * scale,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                unit,
                style: GymTypography.body(
                  color: colors.muted,
                  fontSize: 9 * scale,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SummaryPanel extends StatelessWidget {
  const SummaryPanel({
    required this.title,
    required this.value,
    required this.onEdit,
    required this.child,
    this.scale = 1.0,
    super.key,
  });

  final String title;
  final String value;
  final VoidCallback onEdit;
  final Widget child;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.all(13 * scale),
      decoration: onboardingCardDecoration(
        context,
        radius: 16 * scale,
        scale: scale,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: onboardingLabelStyle(
                        context,
                        scale,
                      ).copyWith(fontSize: 8.5 * scale),
                    ),
                    Text(
                      value,
                      style: GymTypography.body(
                        color: colors.text,
                        fontSize: 12 * scale,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onEdit,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                child: Text(
                  'Edit',
                  style: GymTypography.body(
                    color: colors.accent,
                    fontSize: 11 * scale,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 9 * scale),
          child,
        ],
      ),
    );
  }
}

/// Stadium-shaped outlined CTA matching `AuthPrimaryButton` height for the
/// empty/skip state of optional onboarding steps.
class OnboardingOutlineButton extends StatelessWidget {
  const OnboardingOutlineButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 52 * scale),
      ),
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text,
          side: BorderSide(color: colors.hairline, width: 1.2),
          backgroundColor: colors.fill,
          shape: const StadiumBorder(),
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 12 * scale,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GymTypography.display(
            color: colors.muted,
            fontSize: 15 * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3 * scale,
          ),
        ),
      ),
    );
  }
}

class OnboardingChip extends StatelessWidget {
  const OnboardingChip({required this.text, this.scale = 1.0, super.key});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 6 * scale,
      ),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(20 * scale),
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        text,
        style: GymTypography.body(
          color: colors.text,
          fontSize: 11 * scale,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
