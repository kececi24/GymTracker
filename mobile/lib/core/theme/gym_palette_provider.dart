import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'gym_theme.dart';

/// Holds the active 4-color [GymViaPalette] across Flutter UI and Rive bindings.
class GymPaletteNotifier extends Notifier<GymViaPalette> {
  @override
  GymViaPalette build() => GymViaPalette.electricMint;

  void setPalette(GymViaPalette palette) {
    state = palette;
  }

  void setByRiveIndex(int index) {
    state = GymViaPalette.fromRiveIndex(index);
  }

  void cycle() {
    state = state.next;
  }
}

final gymPaletteProvider =
    NotifierProvider<GymPaletteNotifier, GymViaPalette>(
      GymPaletteNotifier.new,
    );
