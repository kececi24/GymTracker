import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../../data/onboarding_options.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

/// Compact 2-column training styles grid so all 6 optional styles fit above
/// the fold on standard viewports without scrolling.
class TrainingStylesStepScreen extends StatelessWidget {
  const TrainingStylesStepScreen({
    required this.selectedStyles,
    required this.scale,
    required this.onToggleStyle,
    super.key,
  });

  final Set<String> selectedStyles;
  final double scale;
  final ValueChanged<String> onToggleStyle;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingHeader(
          eyebrow: 'Optional',
          title: 'How do you like to train?',
          subtitle: 'Pick up to 3 styles you enjoy most.',
          scale: s,
        ),
        SizedBox(height: 18 * s),
        Row(
          children: [
            Expanded(
              child: Text(
                'Preferred styles',
                style: GymTypography.body(
                  color: palette.text,
                  fontSize: 14.5 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 10 * s,
                vertical: 4 * s,
              ),
              decoration: BoxDecoration(
                color: selectedStyles.isNotEmpty
                    ? palette.accentTint
                    : palette.card,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selectedStyles.isNotEmpty
                      ? palette.accentBorder
                      : palette.border,
                ),
              ),
              child: Text(
                '${selectedStyles.length} / $maxOnboardingTrainingStyles',
                style: GymTypography.body(
                  color: selectedStyles.isNotEmpty
                      ? palette.accent
                      : palette.muted,
                  fontSize: 12 * s,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12 * s),
        LayoutBuilder(
          builder: (context, constraints) {
            final singleColumn =
                constraints.maxWidth < 310 ||
                MediaQuery.textScalerOf(context).scale(1) >= 1.5;

            if (singleColumn) {
              return Column(
                children: [
                  for (final option in exercisePreferenceOptions) ...[
                    _styleTile(context, option, s, compactRow: true),
                    SizedBox(height: 9 * s),
                  ],
                ],
              );
            }

            final rows = <Widget>[];
            for (var i = 0; i < exercisePreferenceOptions.length; i += 2) {
              final left = exercisePreferenceOptions[i];
              final right = i + 1 < exercisePreferenceOptions.length
                  ? exercisePreferenceOptions[i + 1]
                  : null;
              if (i > 0) rows.add(SizedBox(height: 10 * s));
              rows.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _styleTile(context, left, s, compactRow: false),
                      ),
                      SizedBox(width: 10 * s),
                      Expanded(
                        child: right != null
                            ? _styleTile(context, right, s, compactRow: false)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              );
            }
            return Column(children: rows);
          },
        ),
      ],
    );
  }

  Widget _styleTile(
    BuildContext context,
    ChoiceOption option,
    double s, {
    required bool compactRow,
  }) {
    final palette = OnboardingPalette.of(context);
    final active = selectedStyles.contains(option.id);
    final disabled =
        !active && selectedStyles.length >= maxOnboardingTrainingStyles;

    return Opacity(
      opacity: disabled ? 0.42 : 1.0,
      child: SelectablePanel(
        key: ValueKey('onboarding-style-${option.id}'),
        selected: active,
        scale: s,
        onTap: disabled ? null : () => onToggleStyle(option.id),
        padding: EdgeInsets.all(14 * s),
        child: compactRow
            ? Row(
                children: [
                  _iconBadge(palette, option.icon, active, s),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Text(
                      option.title,
                      style: GymTypography.body(
                        color: palette.text,
                        fontSize: 14 * s,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    active ? Icons.check_circle : Icons.circle_outlined,
                    size: 19 * s,
                    color: active ? palette.accent : palette.muted,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _iconBadge(palette, option.icon, active, s),
                      Icon(
                        active ? Icons.check_circle : Icons.circle_outlined,
                        size: 19 * s,
                        color: active ? palette.accent : palette.muted,
                      ),
                    ],
                  ),
                  SizedBox(height: 14 * s),
                  Text(
                    option.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.body(
                      color: palette.text,
                      fontSize: 14 * s,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _iconBadge(
    OnboardingPalette palette,
    IconData icon,
    bool active,
    double s,
  ) => Container(
    width: 38 * s,
    height: 38 * s,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: active ? palette.accentIconBg : palette.cardFill,
      borderRadius: BorderRadius.circular(11 * s),
    ),
    child: Icon(
      icon,
      size: 20 * s,
      color: active ? palette.accent : palette.text,
    ),
  );
}
