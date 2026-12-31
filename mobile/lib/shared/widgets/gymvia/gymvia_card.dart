import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import 'tactile_pressable.dart';

/// Crisp GymVia surface card matching `gymvia-rive` (`20-24px` radius, subtle
/// `1.2px` hairline or theme-accent border, and soft diffused elevation).
class GymViaCard extends StatelessWidget {
  const GymViaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.highlighted = false,
    this.elevated = true,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
    this.haptic = TactileHaptic.light,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool highlighted;
  final bool elevated;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final TactileHaptic haptic;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final resolvedBg = backgroundColor ?? colors.card;
    final resolvedBorder =
        borderColor ?? (highlighted ? colors.accentHairline : colors.hairline);

    final card = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: kGymViaEaseOut,
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: resolvedBorder,
          width: highlighted ? 1.4 : 1.2,
        ),
        boxShadow: elevated && isLight
            ? [
                BoxShadow(
                  color: const Color(0xFF11161A).withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: child,
    );

    if (onTap == null) {
      return semanticLabel == null
          ? card
          : Semantics(label: semanticLabel, child: card);
    }

    return TactilePressable(
      onTap: onTap,
      haptic: haptic,
      semanticLabel: semanticLabel,
      child: card,
    );
  }
}
