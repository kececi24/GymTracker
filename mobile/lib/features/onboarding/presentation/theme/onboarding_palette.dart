import 'package:flutter/material.dart';

/// Scoped visual palette for the onboarding flow.
///
/// Dark mode uses a pure matte black canvas with neutral charcoal cards and
/// the unified workout-logging red accent (`#C93000`) so navigation feels warm,
/// crisp, and effortless without cold purple tones.
@immutable
class OnboardingPalette {
  const OnboardingPalette({
    required this.background,
    required this.card,
    required this.cardFill,
    required this.border,
    required this.subtleBorder,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.accentIconBg,
    required this.accentBorder,
    required this.progressTrack,
    required this.isDark,
  });

  final Color background;
  final Color card;
  final Color cardFill;
  final Color border;
  final Color subtleBorder;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color accentTint;
  final Color accentIconBg;
  final Color accentBorder;
  final Color progressTrack;
  final bool isDark;

  static const Color primaryAccent = Color(0xFFC93000);

  static const OnboardingPalette dark = OnboardingPalette(
    background: Color(0xFF000000),
    card: Color(0xFF141414),
    cardFill: Color(0xFF1E1E1E),
    border: Color(0xFF282828),
    subtleBorder: Color(0xFF1F1F1F),
    text: Color(0xFFF5F5F5),
    muted: Color(0xFF9A9A9A),
    accent: primaryAccent,
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0x24C93000),
    accentIconBg: Color(0x33C93000),
    accentBorder: Color(0xD9C93000),
    progressTrack: Color(0xFF2A2A2A),
    isDark: true,
  );

  static const OnboardingPalette light = OnboardingPalette(
    background: Color(0xFFF8F8F8),
    card: Color(0xFFFFFFFF),
    cardFill: Color(0xFFEFEFEF),
    border: Color(0xFFE2E2E2),
    subtleBorder: Color(0xFFEAEAEA),
    text: Color(0xFF121212),
    muted: Color(0xFF5F5F5F),
    accent: primaryAccent,
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0x14C93000),
    accentIconBg: Color(0x1FC93000),
    accentBorder: Color(0xE6C93000),
    progressTrack: Color(0xFFDCDCDC),
    isDark: false,
  );

  static OnboardingPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
