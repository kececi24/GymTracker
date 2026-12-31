import 'package:flutter/material.dart';

/// The 4 live GymVia accent palettes, matching `gymvia-rive/data/theme_tokens.rml`.
///
/// The enum order (`0..3`) intentionally mirrors `WorkoutVM.onbGoal` in Rive so
/// Flutter and Rive Data Binding stay 1:1 synced.
enum GymViaPalette {
  electricMint(
    riveIndex: 0,
    label: 'Electric Mint',
    primary: Color(0xFF18C973),
    bright: Color(0xFF6EF7A9),
    deep: Color(0xFF0D7A44),
    soft: Color(0xFFEAFBF1),
    canvas: Color(0xFFF4F7F5),
    hairline: Color(0xFFA8EBC2),
  ),
  coralFlame(
    riveIndex: 1,
    label: 'Coral Flame',
    primary: Color(0xFFFF6B35),
    bright: Color(0xFFFFA982),
    deep: Color(0xFFC93D10),
    soft: Color(0xFFFFEFE8),
    canvas: Color(0xFFFCF6F3),
    hairline: Color(0xFFFFCBB4),
  ),
  championshipGold(
    riveIndex: 2,
    label: 'Championship Gold',
    primary: Color(0xFFF59E0B),
    bright: Color(0xFFFCD34D),
    deep: Color(0xFFB46900),
    soft: Color(0xFFFFF7E3),
    canvas: Color(0xFFFCF9F1),
    hairline: Color(0xFFFCE0A2),
  ),
  skyCyan(
    riveIndex: 3,
    label: 'Sky Cyan',
    primary: Color(0xFF0EA5E9),
    bright: Color(0xFF7DD3FC),
    deep: Color(0xFF0369A1),
    soft: Color(0xFFE8F6FE),
    canvas: Color(0xFFF3F9FD),
    hairline: Color(0xFFBAE6FD),
  );

  const GymViaPalette({
    required this.riveIndex,
    required this.label,
    required this.primary,
    required this.bright,
    required this.deep,
    required this.soft,
    required this.canvas,
    required this.hairline,
  });

  final int riveIndex;
  final String label;
  final Color primary;
  final Color bright;
  final Color deep;
  final Color soft;
  final Color canvas;
  final Color hairline;

  // The artwork uses the original bright primary tokens. Controls and small
  // accent text need a deeper shade on the light canvas, especially for gold.
  Color get lightAccentInk =>
      this == championshipGold ? const Color(0xFF995C00) : deep;

  GymViaPalette get next =>
      GymViaPalette.values[(index + 1) % GymViaPalette.values.length];

  static GymViaPalette fromRiveIndex(int index) {
    final normalized = index % GymViaPalette.values.length;
    return GymViaPalette.values[normalized < 0
        ? normalized + GymViaPalette.values.length
        : normalized];
  }
}

@immutable
class GymColors extends ThemeExtension<GymColors> {
  const GymColors({
    required this.page,
    required this.background,
    required this.heroStart,
    required this.heroEnd,
    required this.surface,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.electric,
    required this.purple,
    required this.green,
    required this.amber,
    required this.peach,
    required this.yellow,
    required this.red,
    required this.hairline,
    required this.fill,
    required this.chip,
    required this.track,
    required this.radarLabel,
    this.palette = GymViaPalette.electricMint,
    this.accentBright = const Color(0xFF6EF7A9),
    this.accentSoft = const Color(0xFFEAFBF1),
    this.accentDeep = const Color(0xFF0D7A44),
    this.accentHairline = const Color(0xFFA8EBC2),
  });

  final Color page;
  final Color background;
  final Color heroStart;
  final Color heroEnd;
  final Color surface;
  final Color card;
  final Color text;
  final Color muted;
  final Color accent;
  final Color electric;
  final Color purple;
  final Color green;
  final Color amber;
  final Color peach;
  final Color yellow;
  final Color red;
  final Color hairline;
  final Color fill;
  final Color chip;
  final Color track;
  final Color radarLabel;

  /// Active 4-color GymVia palette and additive Rive design-system tokens.
  final GymViaPalette palette;
  final Color accentBright;
  final Color accentSoft;
  final Color accentDeep;
  final Color accentHairline;

  static const dark = GymColors(
    page: Color(0xFF050508),
    background: Color(0xFF080810),
    heroStart: Color(0xFF0A0A14),
    heroEnd: Color(0xFF0D0D1C),
    surface: Color(0xFF10101E),
    card: Color(0xFF13131F),
    text: Color(0xFFF0F0F8),
    muted: Color(0xFF9292AE),
    accent: Color(0xFFFF3D00),
    electric: Color(0xFF00E5FF),
    purple: Color(0xFFA855F7),
    green: Color(0xFF22C55E),
    amber: Color(0xFFF59E0B),
    peach: Color(0xFFFF8C42),
    yellow: Color(0xFFFACC15),
    red: Color(0xFFF24455),
    hairline: Color(0x12FFFFFF),
    fill: Color(0x0AFFFFFF),
    chip: Color(0x8C0C0C14),
    track: Color(0x0DFFFFFF),
    radarLabel: Color(0xB3FFFFFF),
    palette: GymViaPalette.electricMint,
    accentBright: Color(0xFF6EF7A9),
    accentSoft: Color(0x2918C973),
    accentDeep: Color(0xFF6EF7A9),
    accentHairline: Color(0x5718C973),
  );

  static const light = GymColors(
    page: Color(0xFFE4E4EC),
    background: Color(0xFFF3F3F7),
    heroStart: Color(0xFFFBFBFC),
    heroEnd: Color(0xFFEEF0F5),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    text: Color(0xFF14141C),
    muted: Color(0xFF58586E),
    accent: Color(0xFFCC2E00),
    electric: Color(0xFF097B8A),
    purple: Color(0xFF7C3AED),
    green: Color(0xFF15803D),
    amber: Color(0xFFC2410C),
    peach: Color(0xFFB84810),
    yellow: Color(0xFF8F5A00),
    red: Color(0xFFC81E32),
    hairline: Color(0x1A141424),
    fill: Color(0x0A141424),
    chip: Color(0xE0FFFFFF),
    track: Color(0x14141424),
    radarLabel: Color(0xB3141424),
    palette: GymViaPalette.electricMint,
    accentBright: Color(0xFF6EF7A9),
    accentSoft: Color(0xFFEAFBF1),
    accentDeep: Color(0xFF0D7A44),
    accentHairline: Color(0xFFA8EBC2),
  );

  /// Builds a light or dark [GymColors] instance tinted with [palette].
  static GymColors forPalette(Brightness brightness, GymViaPalette palette) {
    if (brightness == Brightness.dark) {
      return dark.copyWith(
        palette: palette,
        accent: palette.primary,
        accentBright: palette.bright,
        accentSoft: palette.primary.withValues(alpha: 0.16),
        accentDeep: palette.bright,
        accentHairline: palette.primary.withValues(alpha: 0.34),
      );
    }
    return light.copyWith(
      palette: palette,
      page: palette.canvas,
      background: palette.canvas,
      heroStart: const Color(0xFFFFFFFF),
      heroEnd: palette.soft,
      text: const Color(0xFF11161A),
      muted: const Color(0xFF64727D),
      hairline: const Color(0xFFE3EAE6),
      fill: const Color(0xFFF3F6F4),
      track: const Color(0xFFEDF2EF),
      accent: palette.lightAccentInk,
      accentBright: palette.bright,
      accentSoft: palette.soft,
      accentDeep: palette.lightAccentInk,
      accentHairline: palette.hairline,
    );
  }

  @override
  GymColors copyWith({
    Color? page,
    Color? background,
    Color? heroStart,
    Color? heroEnd,
    Color? surface,
    Color? card,
    Color? text,
    Color? muted,
    Color? accent,
    Color? electric,
    Color? purple,
    Color? green,
    Color? amber,
    Color? peach,
    Color? yellow,
    Color? red,
    Color? hairline,
    Color? fill,
    Color? chip,
    Color? track,
    Color? radarLabel,
    GymViaPalette? palette,
    Color? accentBright,
    Color? accentSoft,
    Color? accentDeep,
    Color? accentHairline,
  }) => GymColors(
    page: page ?? this.page,
    background: background ?? this.background,
    heroStart: heroStart ?? this.heroStart,
    heroEnd: heroEnd ?? this.heroEnd,
    surface: surface ?? this.surface,
    card: card ?? this.card,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    electric: electric ?? this.electric,
    purple: purple ?? this.purple,
    green: green ?? this.green,
    amber: amber ?? this.amber,
    peach: peach ?? this.peach,
    yellow: yellow ?? this.yellow,
    red: red ?? this.red,
    hairline: hairline ?? this.hairline,
    fill: fill ?? this.fill,
    chip: chip ?? this.chip,
    track: track ?? this.track,
    radarLabel: radarLabel ?? this.radarLabel,
    palette: palette ?? this.palette,
    accentBright: accentBright ?? this.accentBright,
    accentSoft: accentSoft ?? this.accentSoft,
    accentDeep: accentDeep ?? this.accentDeep,
    accentHairline: accentHairline ?? this.accentHairline,
  );

  @override
  GymColors lerp(covariant GymColors? other, double t) {
    if (other == null) return this;
    return GymColors(
      page: Color.lerp(page, other.page, t)!,
      background: Color.lerp(background, other.background, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      electric: Color.lerp(electric, other.electric, t)!,
      purple: Color.lerp(purple, other.purple, t)!,
      green: Color.lerp(green, other.green, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      peach: Color.lerp(peach, other.peach, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
      red: Color.lerp(red, other.red, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      chip: Color.lerp(chip, other.chip, t)!,
      track: Color.lerp(track, other.track, t)!,
      radarLabel: Color.lerp(radarLabel, other.radarLabel, t)!,
      palette: t < 0.5 ? palette : other.palette,
      accentBright: Color.lerp(accentBright, other.accentBright, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      accentHairline: Color.lerp(accentHairline, other.accentHairline, t)!,
    );
  }
}

extension GymThemeContext on BuildContext {
  GymColors get gym => Theme.of(this).extension<GymColors>()!;
}

ThemeData buildGymTheme(Brightness brightness, {GymViaPalette? palette}) {
  final colors = palette != null
      ? GymColors.forPalette(brightness, palette)
      : (brightness == Brightness.dark ? GymColors.dark : GymColors.light);
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.accent,
    brightness: brightness,
    primary: colors.accent,
    surface: colors.surface,
    onSurface: colors.text,
  );
  final base = ThemeData(brightness: brightness, useMaterial3: true);
  const minTarget = Size(48, 48);
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: colors.page,
    cardColor: colors.card,
    dividerColor: colors.hairline,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: minTarget),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: minTarget),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: minTarget),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: minTarget),
    ),
    extensions: [colors],
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: colors.text,
      displayColor: colors.text,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: InputBorder.none,
      contentPadding: EdgeInsets.zero,
    ),
  );
}
