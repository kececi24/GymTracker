import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../theme/onboarding_palette.dart';

BoxDecoration onboardingCardDecoration(
  BuildContext context, {
  required double radius,
  double scale = 1.0,
}) {
  final palette = OnboardingPalette.of(context);
  return BoxDecoration(
    color: palette.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: palette.border),
    boxShadow: palette.isDark
        ? null
        : [
            BoxShadow(
              color: const Color(0xFF000000).withValues(alpha: .04),
              blurRadius: 18 * scale,
              offset: Offset(0, 6 * scale),
            ),
          ],
  );
}

TextStyle onboardingLabelStyle(BuildContext context, double scale) =>
    GymTypography.body(
      color: OnboardingPalette.of(context).muted,
      fontSize: 12 * scale,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2 * scale,
    );

/// Sentence-case Inter header replacing the legacy all-caps Oswald `StepTitle`.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.centered = false,
    this.scale = 1.0,
    super.key,
  });

  final String? eyebrow;
  final String title;
  final String? subtitle;
  final bool centered;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    final align = centered ? TextAlign.center : TextAlign.start;

    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (eyebrow != null && eyebrow!.trim().isNotEmpty) ...[
          Text(
            eyebrow!.toUpperCase(),
            textAlign: align,
            style: GymTypography.body(
              color: palette.accent,
              fontSize: 11 * s,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4 * s,
            ),
          ),
          SizedBox(height: 8 * s),
        ],
        Text(
          title,
          textAlign: align,
          style: GymTypography.body(
            color: palette.text,
            fontSize: 30 * s,
            fontWeight: FontWeight.w800,
            height: 1.1,
            letterSpacing: -0.7 * s,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
          SizedBox(height: 8 * s),
          Text(
            subtitle!,
            textAlign: align,
            style: GymTypography.body(
              color: palette.muted,
              fontSize: 14 * s,
              fontWeight: FontWeight.w400,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}

/// Unified primary CTA button for onboarding steps.
class OnboardingPrimaryButton extends StatelessWidget {
  const OnboardingPrimaryButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.isLoading = false,
    this.showArrow = false,
    this.scale = 1.0,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool isLoading;
  final bool showArrow;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 54 * s),
      ),
      child: FilledButton(
        key: buttonKey,
        onPressed: isLoading
            ? null
            : onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          disabledBackgroundColor: palette.cardFill,
          foregroundColor: palette.onAccent,
          disabledForegroundColor: palette.muted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15 * s),
          ),
          elevation: 0,
          padding: EdgeInsets.symmetric(horizontal: 20 * s, vertical: 14 * s),
        ),
        child: isLoading
            ? SizedBox(
                width: 20 * s,
                height: 20 * s,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: palette.onAccent,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: GymTypography.body(
                        color: onPressed == null
                            ? palette.muted
                            : palette.onAccent,
                        fontSize: 15.5 * s,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1 * s,
                      ),
                    ),
                  ),
                  if (showArrow) ...[
                    SizedBox(width: 8 * s),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 19 * s,
                      color: onPressed == null
                          ? palette.muted
                          : palette.onAccent,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Subtle informational note row or bordered card used on onboarding steps.
class OnboardingInfoBanner extends StatelessWidget {
  const OnboardingInfoBanner({
    required this.icon,
    required this.text,
    this.bordered = false,
    this.accentIcon = false,
    this.scale = 1.0,
    super.key,
  });

  final IconData icon;
  final String text;
  final bool bordered;
  final bool accentIcon;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: 18 * s,
          color: accentIcon ? palette.accent : palette.muted,
        ),
        SizedBox(width: 10 * s),
        Expanded(
          child: Text(
            text,
            style: GymTypography.body(
              color: palette.muted,
              fontSize: 12.5 * s,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
    if (!bordered) return row;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 12 * s),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14 * s),
        border: Border.all(color: palette.border),
      ),
      child: row,
    );
  }
}

class SelectablePanel extends StatelessWidget {
  const SelectablePanel({
    required this.selected,
    required this.onTap,
    required this.child,
    this.padding,
    this.radius,
    this.scale = 1.0,
    super.key,
  });

  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets? padding;
  final double? radius;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final effectiveRadius = radius ?? (15 * scale);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          borderRadius: BorderRadius.circular(effectiveRadius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: padding ?? EdgeInsets.all(14 * scale),
            decoration: BoxDecoration(
              color: selected ? palette.accentTint : palette.card,
              borderRadius: BorderRadius.circular(effectiveRadius),
              border: Border.all(
                color: selected ? palette.accentBorder : palette.border,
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
    final palette = OnboardingPalette.of(context);
    return SelectablePanel(
      selected: selected,
      onTap: onTap,
      scale: scale,
      padding: EdgeInsets.symmetric(
        horizontal: 15 * scale,
        vertical: 13 * scale,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.title,
                  style: GymTypography.body(
                    color: palette.text,
                    fontSize: 15 * scale,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (option.description.isNotEmpty) ...[
                  SizedBox(height: 2 * scale),
                  Text(
                    option.description,
                    style: GymTypography.body(
                      color: palette.muted,
                      fontSize: 12.5 * scale,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 10 * scale),
          Icon(
            selected ? Icons.check_rounded : Icons.circle_outlined,
            color: selected ? palette.accent : palette.muted,
            size: 20 * scale,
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
              child: Text(label, style: onboardingLabelStyle(context, scale)),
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
    this.labels,
    this.scale = 1.0,
    super.key,
  });

  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelected;
  final Map<String, String>? labels;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    return Container(
      padding: EdgeInsets.all(3 * scale),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12 * scale),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: values.map((value) {
          final active = selected == value;
          final label = labels?[value] ?? value.toUpperCase();
          return Semantics(
            button: true,
            selected: active,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(value);
              },
              borderRadius: BorderRadius.circular(9 * scale),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: 14 * scale,
                  vertical: 6 * scale,
                ),
                decoration: BoxDecoration(
                  color: active ? palette.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9 * scale),
                ),
                child: Text(
                  label,
                  style: GymTypography.body(
                    color: active ? palette.onAccent : palette.muted,
                    fontSize: 12 * scale,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4 * scale,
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
    final palette = OnboardingPalette.of(context);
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
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: GymTypography.body(
                        color: palette.muted,
                        fontSize: 18 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              textAlign: TextAlign.center,
              style: GymTypography.body(
                color: palette.text,
                fontSize: 48 * scale,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2 * scale,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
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
    final palette = OnboardingPalette.of(context);
    return IconButton(
      onPressed: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      style: IconButton.styleFrom(
        backgroundColor: palette.card,
        foregroundColor: palette.text,
        side: BorderSide(color: palette.border),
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
    final palette = OnboardingPalette.of(context);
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
                ).copyWith(fontSize: 9 * scale),
              ),
              SizedBox(height: 2 * scale),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: GymTypography.body(
                    color: palette.accent,
                    fontSize: 22 * scale,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                unit,
                style: GymTypography.body(
                  color: palette.muted,
                  fontSize: 10 * scale,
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
    final palette = OnboardingPalette.of(context);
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
                      ).copyWith(fontSize: 9.5 * scale),
                    ),
                    Text(
                      value,
                      style: GymTypography.body(
                        color: palette.text,
                        fontSize: 12.5 * scale,
                        fontWeight: FontWeight.w700,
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
                    color: palette.accent,
                    fontSize: 12 * scale,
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

/// Outlined secondary button for onboarding actions (e.g., Skip / Continue without setup).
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
    final palette = OnboardingPalette.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: math.max(48.0, 52 * scale),
      ),
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.text,
          side: BorderSide(color: palette.border, width: 1.2),
          backgroundColor: palette.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15 * scale),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 12 * scale,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GymTypography.body(
            color: palette.muted,
            fontSize: 14.5 * scale,
            fontWeight: FontWeight.w600,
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
    final palette = OnboardingPalette.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 6 * scale,
      ),
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: BorderRadius.circular(20 * scale),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        text,
        style: GymTypography.body(
          color: palette.text,
          fontSize: 11.5 * scale,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
