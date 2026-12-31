import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_palette_provider.dart';
import '../../core/theme/gym_theme.dart';
import 'gymvia_rive_loader.dart';

/// 1-tap glossy 4-color live theme orb button backed by `ThemeOrbButton`
/// (`0:9100`). Tapping cycles [gymPaletteProvider] across Mint -> Coral ->
/// Gold -> Sky and updates both Flutter UI and every mounted Rive artboard.
class RiveThemeOrbButton extends ConsumerStatefulWidget {
  const RiveThemeOrbButton({super.key, this.size = 36, this.onPaletteChanged});

  final double size;
  final ValueChanged<GymViaPalette>? onPaletteChanged;

  @override
  ConsumerState<RiveThemeOrbButton> createState() => _RiveThemeOrbButtonState();
}

class _RiveThemeOrbButtonState extends ConsumerState<RiveThemeOrbButton> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    _controller = bundle.createController(GymViaArtboards.themeOrbButton);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _cycleTheme() {
    HapticFeedback.selectionClick();
    ref.read(gymPaletteProvider.notifier).cycle();
    final next = ref.read(gymPaletteProvider);
    widget.onPaletteChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(gymPaletteProvider);
    final bundle = ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final goal = controller?.viewModelInstance?.number('onbGoal');
    if (goal != null && goal.value != palette.riveIndex.toDouble()) {
      goal.value = palette.riveIndex.toDouble();
    }

    return Semantics(
      button: true,
      label: 'Switch color theme, current ${palette.label}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _cycleTheme,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: controller != null
                  ? IgnorePointer(
                      child: rive.RiveWidget(
                        controller: controller,
                        fit: rive.Fit.contain,
                        keyboardFocus: false,
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.hairline, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: palette.primary.withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(widget.size * 0.18),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [palette.bright, palette.primary],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
