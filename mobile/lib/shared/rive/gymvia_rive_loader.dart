import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_palette_provider.dart';
import '../../core/theme/gym_theme.dart';

/// Asset path to the lean animations-only Rive bundle exported by
/// `gymvia-rive/export_flutter_riv.ps1`.
const String kGymViaAnimationsAsset = 'assets/rive/gymvia_animations.riv';

/// Canonical artboard names exported inside [kGymViaAnimationsAsset].
abstract final class GymViaArtboards {
  static const String gimoMascot = 'GimoMascot';
  static const String gimoSideRun = 'GimoSideRun';
  static const String greenSpinOverlay = 'GreenSpinOverlay';
  static const String setCheckButton = 'SetCheckButton';
  static const String restTimerCard = 'RestTimerCard';
  static const String celebrationOverlay = 'CelebrationOverlay';
  static const String focusMusclesBody = 'FocusMusclesBody';
  static const String themeOrbButton = 'ThemeOrbButton';
  static const String bicepsLogo = 'BicepsLogo';
}

/// Manages one-time native Rive runtime initialization and test-environment
/// detection so headless `flutter test` runs stay fast and flake-free.
abstract final class GymViaRiveRuntime {
  static Future<rive.Factory?>? _initFuture;
  static rive.Factory? _factory;

  /// Allows tests to override test-mode detection explicitly if needed.
  @visibleForTesting
  static bool? debugForceFallback;

  static bool get isTestEnvironment {
    if (debugForceFallback != null) return debugForceFallback!;
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('Test');
  }

  static rive.Factory? get factory => _factory;

  /// Initializes Rive once and picks [rive.Factory.rive] when the native GPU
  /// renderer is ready, falling back to [rive.Factory.flutter] when unavailable
  /// or `null` if native initialization fails (or during headless widget tests).
  static Future<rive.Factory?> ensureInitialized() {
    if (isTestEnvironment) return Future<rive.Factory?>.value(null);
    return _initFuture ??= _initInternal();
  }

  static Future<rive.Factory?> _initInternal() async {
    final result = await rive.RiveNative.init();
    switch (result) {
      case rive.RiveNativeReady():
        _factory = rive.Factory.rive;
      case rive.RiveRendererUnavailable():
        _factory = rive.Factory.flutter;
      case rive.RiveNativeInitFailed():
        _factory = null;
        _initFuture = null;
    }
    return _factory;
  }
}

/// Holds the single preloaded [rive.File] and shared global `GymViaTheme`
/// ViewModel instance so every mounted Rive widget updates live when
/// [gymPaletteProvider] changes.
class GymViaRiveBundle {
  GymViaRiveBundle({required this.file, required this.themeInstance});

  final rive.File file;
  final rive.BindableViewModelInstance? themeInstance;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// Pushes all [GymViaPalette] tokens directly into Rive's global
  /// `GymViaTheme` ViewModel (`0:60`), updating every bound artboard at once.
  void applyPalette(GymViaPalette palette) {
    final theme = themeInstance;
    if (_disposed || theme == null || theme.isDisposed) return;

    theme.color('bgCanvas')?.value = palette.canvas;
    theme.color('bgCard')?.value = const Color(0xFFFFFFFF);
    theme.color('bgMintSoft')?.value = palette.soft;
    theme.color('accentMint')?.value = palette.primary;
    theme.color('accentBright')?.value = palette.bright;
    theme.color('accentDeep')?.value = palette.deep;
    theme.color('borderHairline')?.value = palette.hairline;
  }

  /// Creates a [rive.RiveWidgetController] for [artboardName] wired to the
  /// shared global `GymViaTheme` instance so theme switches happen live.
  rive.RiveWidgetController? createController(String artboardName) {
    if (_disposed) return null;
    try {
      final sharedTheme = themeInstance;
      final globals = <String, rive.DataBind>{
        if (sharedTheme != null && !sharedTheme.isDisposed)
          'GymViaTheme': rive.DataBind.byInstance(sharedTheme),
      };
      return rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName(artboardName),
        globals: globals,
      );
    } catch (e) {
      debugPrint('GymViaRiveBundle: failed to load "$artboardName": $e');
      return null;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    themeInstance?.dispose();
    file.dispose();
  }
}

/// Preloads [kGymViaAnimationsAsset] once for the lifetime of the app and keeps
/// its global `GymViaTheme` ViewModel synced with [gymPaletteProvider].
///
/// Returns `null` in headless `flutter test` or if native Rive fails to boot,
/// allowing every widget in `lib/shared/rive/` to render its lightweight
/// native Flutter fallback seamlessly.
final gymViaRiveBundleProvider = FutureProvider<GymViaRiveBundle?>((ref) async {
  final factory = await GymViaRiveRuntime.ensureInitialized();
  if (!ref.mounted || factory == null) return null;

  final bundle = await loadGymViaRiveBundle(factory);
  if (bundle == null) return null;
  if (!ref.mounted) {
    bundle.dispose();
    return null;
  }
  bundle.applyPalette(ref.read(gymPaletteProvider));

  ref.listen<GymViaPalette>(gymPaletteProvider, (_, next) {
    bundle.applyPalette(next);
  });

  ref.onDispose(bundle.dispose);
  return bundle;
});

/// Load and bind the actual shipped asset (also exercised by the native smoke test).
Future<GymViaRiveBundle?> loadGymViaRiveBundle(rive.Factory factory) async {
  rive.File? loadedFile;
  try {
    loadedFile = await rive.File.asset(
      kGymViaAnimationsAsset,
      riveFactory: factory,
    );
  } catch (e) {
    debugPrint('GymViaRiveBundle: failed to load $kGymViaAnimationsAsset: $e');
    return null;
  }
  if (loadedFile == null) return null;

  rive.BindableViewModelInstance? themeInstance;
  final themeVm = loadedFile.viewModelByName('GymViaTheme');
  try {
    themeInstance = themeVm?.createDefaultInstance();
  } finally {
    themeVm?.dispose();
  }

  return GymViaRiveBundle(file: loadedFile, themeInstance: themeInstance);
}
