import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Standard GymVia ease-out curve (`Cubic(0.23, 1, 0.32, 1)`) matching the Rive
/// design system's snappy micro-interactions.
const Curve kGymViaEaseOut = Cubic(0.23, 1, 0.32, 1);

/// Haptic intensity for [TactilePressable] interactions.
enum TactileHaptic { none, selection, light, medium }

/// Wraps any interactive widget with Duolingo / iOS tactile scale-down press
/// feedback (`scale: 0.97`, `140ms` ease-out) and optional haptics.
class TactilePressable extends StatefulWidget {
  const TactilePressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.duration = const Duration(milliseconds: 140),
    this.haptic = TactileHaptic.light,
    this.semanticLabel,
    this.semanticButton = true,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final Duration duration;
  final TactileHaptic haptic;
  final String? semanticLabel;
  final bool semanticButton;
  final bool enabled;

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable> {
  bool _pressed = false;

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _triggerHaptic() {
    switch (widget.haptic) {
      case TactileHaptic.none:
        return;
      case TactileHaptic.selection:
        HapticFeedback.selectionClick();
      case TactileHaptic.light:
        HapticFeedback.lightImpact();
      case TactileHaptic.medium:
        HapticFeedback.mediumImpact();
    }
  }

  void _handleTap() {
    _triggerHaptic();
    widget.onTap?.call();
  }

  void _handleLongPress() {
    _triggerHaptic();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = AnimatedScale(
      scale: _pressed && !MediaQuery.disableAnimationsOf(context)
          ? widget.pressedScale
          : 1.0,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : widget.duration,
      curve: kGymViaEaseOut,
      child: widget.child,
    );

    if (_isInteractive) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap != null ? _handleTap : null,
        onLongPress: widget.onLongPress != null ? _handleLongPress : null,
        child: content,
      );
    }

    if (widget.semanticLabel != null || widget.semanticButton) {
      content = Semantics(
        button: widget.semanticButton && _isInteractive,
        enabled: _isInteractive,
        label: widget.semanticLabel,
        child: content,
      );
    }

    return content;
  }
}
