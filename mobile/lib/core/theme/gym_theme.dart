import 'package:flutter/material.dart';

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
  );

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
    );
  }
}

extension GymThemeContext on BuildContext {
  GymColors get gym => Theme.of(this).extension<GymColors>()!;
}

ThemeData buildGymTheme(Brightness brightness) {
  final colors = brightness == Brightness.dark
      ? GymColors.dark
      : GymColors.light;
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
