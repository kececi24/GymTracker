import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/gym_theme.dart';
import 'tactile_pressable.dart';

/// Visual treatment for [GymViaSegmentedPill] active segments.
enum GymViaPillStyle {
  /// Solid theme accent fill with white ink (e.g. `Progress | Transform`, `4W | 8W | 12W`).
  solidAccent,

  /// Soft theme tint fill with accent border and primary ink (e.g. `Overview | PRs & History`).
  softTinted,
}

/// Option descriptor for [GymViaSegmentedPill].
class GymViaPillOption<T> {
  const GymViaPillOption({
    required this.value,
    required this.label,
    this.icon,
    this.key,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Key? key;
  final String? semanticLabel;
}

/// Reusable animated pill switcher matching `gymvia-rive`'s segmented controls
/// (`Progress | Transform`, `4W | 8W | 12W`, `kg | reps`, `W | BW`).
class GymViaSegmentedPill<T> extends StatelessWidget {
  const GymViaSegmentedPill({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.style = GymViaPillStyle.solidAccent,
    this.expand = false,
    this.height = 36,
    this.fontSize = 12,
    this.horizontalPadding = 12,
  });

  final List<GymViaPillOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final GymViaPillStyle style;
  final bool expand;
  final double height;
  final double fontSize;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final outerRadius = height / 2;
    final innerRadius = (height - 6) / 2;

    final children = <Widget>[
      for (final option in options)
        _buildItem(
          context,
          option: option,
          colors: colors,
          innerRadius: innerRadius,
        ),
    ];

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(color: colors.hairline, width: 1.2),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _buildItem(
    BuildContext context, {
    required GymViaPillOption<T> option,
    required GymColors colors,
    required double innerRadius,
  }) {
    final isActive = option.value == selected;
    final Color activeBg;
    final Color activeInk;
    final Border? activeBorder;

    switch (style) {
      case GymViaPillStyle.solidAccent:
        activeBg = colors.accent;
        activeInk = Theme.of(context).colorScheme.onPrimary;
        activeBorder = null;
      case GymViaPillStyle.softTinted:
        activeBg = colors.accentSoft;
        activeInk = colors.text;
        activeBorder = Border.all(color: colors.accent, width: 1.3);
    }

    final pill = Semantics(
      selected: isActive,
      button: true,
      label: option.semanticLabel ?? option.label,
      child: GestureDetector(
        key: option.key,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (isActive) return;
          HapticFeedback.selectionClick();
          onSelected(option.value);
        },
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: kGymViaEaseOut,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            color: isActive ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(innerRadius),
            border: isActive ? activeBorder : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (option.icon != null) ...[
                Icon(
                  option.icon,
                  size: fontSize + 2,
                  color: isActive
                      ? (style == GymViaPillStyle.softTinted
                            ? colors.accent
                            : activeInk)
                      : colors.muted,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    color: isActive ? activeInk : colors.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return expand ? Expanded(child: pill) : pill;
  }
}
