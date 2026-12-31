import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import 'gymvia_rive_loader.dart';

/// Full-screen workout completion modal backed by `CelebrationOverlay` (`0:3000`).
class RiveCelebrationOverlay extends ConsumerStatefulWidget {
  const RiveCelebrationOverlay({
    super.key,
    required this.visible,
    this.onDismiss,
    this.summary,
  });

  final bool visible;
  final VoidCallback? onDismiss;

  /// Live session summary. The exported prototype contains fictitious names,
  /// volume and XP; use only its mascot artwork with real Flutter statistics.
  final Widget? summary;

  @override
  ConsumerState<RiveCelebrationOverlay> createState() =>
      _RiveCelebrationOverlayState();
}

class _RiveCelebrationOverlayState
    extends ConsumerState<RiveCelebrationOverlay> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.celebrationOverlay);
    if (created == null) return;
    _controller = created;
    _syncVisibility();
  }

  void _syncVisibility() {
    _controller?.viewModelInstance?.boolean('showCelebration')?.value =
        widget.visible;
  }

  @override
  void didUpdateWidget(covariant RiveCelebrationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      _syncVisibility();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    final bundle = MediaQuery.disableAnimationsOf(context)
        ? null
        : ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final colors = context.gym;

    if (widget.summary case final summary?) {
      return Positioned.fill(
        child: Dialog(
          backgroundColor: colors.card,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller != null &&
                    !MediaQuery.disableAnimationsOf(context))
                  // The mascot is above the prototype's text and sample stats on
                  // the 393x852 artboard (ModalCardWrap -> GimoWinStage).
                  ExcludeSemantics(
                    child: ClipRect(
                      child: SizedBox(
                        width: 142,
                        height: 132,
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: 393,
                          maxWidth: 393,
                          minHeight: 852,
                          maxHeight: 852,
                          child: Transform.translate(
                            offset: const Offset(-125, -253),
                            child: IgnorePointer(
                              child: rive.RiveWidget(
                                controller: controller,
                                fit: rive.Fit.contain,
                                keyboardFocus: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.emoji_events_rounded,
                    size: 52,
                    color: colors.amber,
                  ),
                const SizedBox(height: 8),
                summary,
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('dismiss-workout-summary'),
                  onPressed: widget.onDismiss,
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Positioned.fill(
      child: GestureDetector(
        onTap: widget.onDismiss,
        child: controller != null
            ? rive.RiveWidget(
                controller: controller,
                fit: rive.Fit.cover,
                keyboardFocus: false,
              )
            : ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: colors.accentHairline),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          size: 44,
                          color: colors.amber,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Workout Complete!',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Full-screen 360-degree Gimo turntable spotlight backed by `GreenSpinOverlay`
/// (`0:5000`).
class RiveGreenSpinOverlay extends ConsumerStatefulWidget {
  const RiveGreenSpinOverlay({
    super.key,
    required this.visible,
    this.onDismiss,
  });

  final bool visible;
  final VoidCallback? onDismiss;

  @override
  ConsumerState<RiveGreenSpinOverlay> createState() =>
      _RiveGreenSpinOverlayState();
}

class _RiveGreenSpinOverlayState extends ConsumerState<RiveGreenSpinOverlay> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.greenSpinOverlay);
    if (created == null) return;
    _controller = created;
    _syncVisibility();
  }

  void _syncVisibility() {
    _controller?.viewModelInstance?.boolean('showGreenSpin')?.value =
        widget.visible;
  }

  @override
  void didUpdateWidget(covariant RiveGreenSpinOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      _syncVisibility();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    final bundle = ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    return Positioned.fill(
      child: GestureDetector(
        onTap: widget.onDismiss,
        child: controller != null
            ? rive.RiveWidget(
                controller: controller,
                fit: rive.Fit.cover,
                keyboardFocus: false,
              )
            : ColoredBox(
                color: context.gym.accent.withValues(alpha: 0.92),
                child: const Center(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 56,
                    color: Colors.white,
                  ),
                ),
              ),
      ),
    );
  }
}
