import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';

/// Semantic color tone for [GymViaDeltaBadge].
enum GymViaBadgeTone {
  /// Soft theme tint background with high-contrast text (default feel-good gain).
  softAccent,

  /// Solid theme accent fill with white ink (hero spotlight deltas like `+24%`).
  solidAccent,

  /// Championship gold PR / milestone badge (`+10 kg PR`, `3 left`).
  gold,

  /// Subtle neutral slate pill (`8-WEEK VOLUME`).
  neutral,

  /// Soft amber pending/warning pill (`1 Pending`).
  warning,
}

/// Compact feel-good delta or status pill with tabular figures matching
/// `gymvia-rive`'s Progress & Transformation badges.
class GymViaDeltaBadge extends StatelessWidget {
  const GymViaDeltaBadge({
    super.key,
    required this.label,
    this.icon,
    this.tone = GymViaBadgeTone.softAccent,
    this.fontSize = 10.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
  });

  final String label;
  final IconData? icon;
  final GymViaBadgeTone tone;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final (Color bg, Color fg, Color? border) = switch (tone) {
      GymViaBadgeTone.softAccent => (
        colors.accentSoft,
        isDark ? colors.accentBright : colors.text,
        null,
      ),
      GymViaBadgeTone.solidAccent => (
        colors.accent,
        Theme.of(context).colorScheme.onPrimary,
        null,
      ),
      GymViaBadgeTone.gold => (
        isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
            : const Color(0xFFFFF7E3),
        isDark
            ? const Color(0xFFFCD34D)
            : GymViaPalette.championshipGold.lightAccentInk,
        isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.36)
            : const Color(0xFFFCE0A2),
      ),
      GymViaBadgeTone.neutral => (colors.fill, colors.muted, null),
      GymViaBadgeTone.warning => (
        isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
            : const Color(0xFFFFF7E3),
        isDark
            ? const Color(0xFFFCD34D)
            : GymViaPalette.championshipGold.lightAccentInk,
        null,
      ),
    };

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: fontSize + 1.5,
              color: tone == GymViaBadgeTone.gold
                  ? const Color(0xFFF59E0B)
                  : fg,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: MediaQuery.textScalerOf(context).scale(1) >= 1.5
                  ? 2
                  : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
