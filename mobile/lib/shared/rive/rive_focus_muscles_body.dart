import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import 'gymvia_rive_loader.dart';

/// 5-zone focus muscle selection synced with `FocusMusclesBody` (`0:9200`).
class RiveFocusMusclesBody extends ConsumerStatefulWidget {
  const RiveFocusMusclesBody({
    super.key,
    this.chest = false,
    this.arms = false,
    this.abs = false,
    this.back = false,
    this.legs = false,
    this.width = 140,
    this.height = 220,
    this.semanticLabel = 'Focus muscles silhouette',
  });

  final bool chest;
  final bool arms;
  final bool abs;
  final bool back;
  final bool legs;
  final double width;
  final double height;
  final String semanticLabel;

  @override
  ConsumerState<RiveFocusMusclesBody> createState() =>
      _RiveFocusMusclesBodyState();
}

class _RiveFocusMusclesBodyState extends ConsumerState<RiveFocusMusclesBody> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.focusMusclesBody);
    if (created == null) return;
    _controller = created;
    _syncZones();
  }

  void _syncZones() {
    final vmi = _controller?.viewModelInstance;
    if (vmi == null) return;
    vmi.number('focusChest')?.value = widget.chest ? 1.0 : 0.0;
    vmi.number('focusArms')?.value = widget.arms ? 1.0 : 0.0;
    vmi.number('focusAbs')?.value = widget.abs ? 1.0 : 0.0;
    vmi.number('focusBack')?.value = widget.back ? 1.0 : 0.0;
    vmi.number('focusLegs')?.value = widget.legs ? 1.0 : 0.0;
  }

  @override
  void didUpdateWidget(covariant RiveFocusMusclesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chest != widget.chest ||
        oldWidget.arms != widget.arms ||
        oldWidget.abs != widget.abs ||
        oldWidget.back != widget.back ||
        oldWidget.legs != widget.legs) {
      _syncZones();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final colors = context.gym;

    return Semantics(
      label: widget.semanticLabel,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: controller != null
            ? rive.RiveWidget(
                controller: controller,
                fit: rive.Fit.contain,
                keyboardFocus: false,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.accentHairline, width: 1.2),
                ),
                child: Center(
                  child: Icon(
                    Icons.accessibility_new_rounded,
                    size: widget.width * 0.48,
                    color: colors.accent,
                  ),
                ),
              ),
      ),
    );
  }
}
