import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import 'gymvia_rive_loader.dart';

/// Animated spring-burst set completion checkbox backed by `SetCheckButton`
/// (`0:2000`, bound to `SetItemVM.done`).
class RiveSetCheckButton extends ConsumerStatefulWidget {
  const RiveSetCheckButton({
    super.key,
    required this.completed,
    required this.onChanged,
    this.size = 38,
    this.semanticLabel = 'Complete set',
  });

  final bool completed;
  final ValueChanged<bool>? onChanged;
  final double size;
  final String semanticLabel;

  @override
  ConsumerState<RiveSetCheckButton> createState() => _RiveSetCheckButtonState();
}

class _RiveSetCheckButtonState extends ConsumerState<RiveSetCheckButton> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.setCheckButton);
    if (created == null) return;
    _controller = created;
    _syncDone();
  }

  void _syncDone() {
    _controller?.viewModelInstance?.number('done')?.value = widget.completed
        ? 1.0
        : 0.0;
  }

  @override
  void didUpdateWidget(covariant RiveSetCheckButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completed != widget.completed) {
      _syncDone();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _handleTap() {
    final next = !widget.completed;
    if (next) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    _controller?.viewModelInstance?.number('done')?.value = next ? 1.0 : 0.0;
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final bundle = MediaQuery.disableAnimationsOf(context)
        ? null
        : ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final colors = context.gym;

    return Semantics(
      button: true,
      checked: widget.completed,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onChanged == null ? null : _handleTap,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: controller != null
              ? IgnorePointer(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      rive.RiveWidget(
                        controller: controller,
                        fit: rive.Fit.contain,
                        keyboardFocus: false,
                      ),
                      // Some software renderers may hold the neutral Rive plate
                      // between frames. Keep the accessible, persisted selection
                      // visible without covering the native spring/check burst.
                      if (widget.completed)
                        ExcludeSemantics(
                          child: DecoratedBox(
                            key: const Key('native-checked-mark'),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                widget.size * .32,
                              ),
                              border: Border.all(
                                color: colors.accent,
                                width: 2,
                              ),
                            ),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colors.accent,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(1.5),
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: widget.size * .25,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: const Cubic(0.23, 1, 0.32, 1),
                  decoration: BoxDecoration(
                    color: widget.completed ? colors.accent : colors.surface,
                    borderRadius: BorderRadius.circular(widget.size * 0.32),
                    border: Border.all(
                      color: widget.completed
                          ? colors.accent
                          : colors.accentHairline,
                      width: 1.6,
                    ),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: widget.size * 0.56,
                    color: widget.completed
                        ? Theme.of(context).colorScheme.onPrimary
                        : colors.muted,
                  ),
                ),
        ),
      ),
    );
  }
}
