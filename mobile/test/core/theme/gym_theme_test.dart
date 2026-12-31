import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtracker/core/theme/gym_palette_provider.dart';
import 'package:gymtracker/core/theme/gym_theme.dart';

void main() {
  group('GymViaPalette & GymColors', () {
    test('maps all 4 Rive palettes with exact tokens', () {
      expect(GymViaPalette.electricMint.riveIndex, 0);
      expect(GymViaPalette.electricMint.primary, const Color(0xFF18C973));
      expect(GymViaPalette.coralFlame.riveIndex, 1);
      expect(GymViaPalette.coralFlame.primary, const Color(0xFFFF6B35));
      expect(GymViaPalette.championshipGold.riveIndex, 2);
      expect(GymViaPalette.championshipGold.primary, const Color(0xFFF59E0B));
      expect(GymViaPalette.skyCyan.riveIndex, 3);
      expect(GymViaPalette.skyCyan.primary, const Color(0xFF0EA5E9));
    });

    test('fromRiveIndex wraps safely across positive and negative indices', () {
      expect(GymViaPalette.fromRiveIndex(0), GymViaPalette.electricMint);
      expect(GymViaPalette.fromRiveIndex(4), GymViaPalette.electricMint);
      expect(GymViaPalette.fromRiveIndex(5), GymViaPalette.coralFlame);
      expect(GymViaPalette.fromRiveIndex(-1), GymViaPalette.skyCyan);
    });

    test('buildGymTheme applies palette tokens for light and dark themes', () {
      final lightCoral = buildGymTheme(
        Brightness.light,
        palette: GymViaPalette.coralFlame,
      );
      final lightColors = lightCoral.extension<GymColors>()!;
      expect(lightColors.palette, GymViaPalette.coralFlame);
      expect(lightColors.accent, const Color(0xFFFF6B35));
      expect(lightColors.accentSoft, const Color(0xFFFFEFE8));
      expect(lightColors.accentDeep, const Color(0xFFC93D10));
      expect(lightColors.background, const Color(0xFFFCF6F3));

      final darkSky = buildGymTheme(
        Brightness.dark,
        palette: GymViaPalette.skyCyan,
      );
      final darkColors = darkSky.extension<GymColors>()!;
      expect(darkColors.palette, GymViaPalette.skyCyan);
      expect(darkColors.accent, const Color(0xFF0EA5E9));
      expect(darkColors.accentBright, const Color(0xFF7DD3FC));
      expect(darkColors.background, GymColors.dark.background);
    });

    test('GymColors.lerp transitions additive tokens smoothly', () {
      final mint = GymColors.forPalette(
        Brightness.light,
        GymViaPalette.electricMint,
      );
      final coral = GymColors.forPalette(
        Brightness.light,
        GymViaPalette.coralFlame,
      );
      final mid = mint.lerp(coral, 0.5);
      expect(mid.palette, GymViaPalette.coralFlame);
      expect(mid.accent, Color.lerp(mint.accent, coral.accent, 0.5));
      expect(
        mid.accentHairline,
        Color.lerp(mint.accentHairline, coral.accentHairline, 0.5),
      );
    });
  });

  group('gymPaletteProvider', () {
    test('defaults to electricMint and cycles through all 4 palettes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(gymPaletteProvider), GymViaPalette.electricMint);

      final notifier = container.read(gymPaletteProvider.notifier);
      notifier.cycle();
      expect(container.read(gymPaletteProvider), GymViaPalette.coralFlame);

      notifier.cycle();
      expect(
        container.read(gymPaletteProvider),
        GymViaPalette.championshipGold,
      );

      notifier.cycle();
      expect(container.read(gymPaletteProvider), GymViaPalette.skyCyan);

      notifier.cycle();
      expect(container.read(gymPaletteProvider), GymViaPalette.electricMint);

      notifier.setByRiveIndex(2);
      expect(
        container.read(gymPaletteProvider),
        GymViaPalette.championshipGold,
      );
    });
  });
}
