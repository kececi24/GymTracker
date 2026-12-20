import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Captures the global screen [Rect] of the widget attached to [context].
Rect? captureWidgetRect(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  final topLeft = renderObject.localToGlobal(Offset.zero);
  final rect = topLeft & renderObject.size;
  if (rect.width <= 0 || rect.height <= 0) return null;
  return rect;
}

/// Native widget-style zoom-in / zoom-out container transform route.
///
/// Expands smoothly from [sourceRect] (matching the tapped Home card's bounds
/// and corner radius) to full screen, and reverses back into the same card on
/// pop. Always lays out the destination at full screen dimensions inside a
/// clipped container so intermediate animation frames never trigger layout
/// overflows.
class HomeWidgetZoomRoute<T> extends PageRouteBuilder<T> {
  HomeWidgetZoomRoute({
    required WidgetBuilder builder,
    this.sourceRect,
    this.sourceBorderRadius = 16,
    this.sourceColor,
    super.settings,
  }) : super(
         opaque: false,
         barrierDismissible: false,
         transitionDuration: const Duration(milliseconds: 340),
         reverseTransitionDuration: const Duration(milliseconds: 280),
         pageBuilder: (context, animation, secondaryAnimation) =>
             builder(context),
       );

  final Rect? sourceRect;
  final double sourceBorderRadius;
  final Color? sourceColor;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context) ||
        animation.status == AnimationStatus.completed) {
      return child;
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    final rect = sourceRect;
    if (rect == null) {
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
          child: child,
        ),
      );
    }

    final screenSize = MediaQuery.sizeOf(context);
    final targetRect = Offset.zero & screenSize;
    final startColor = sourceColor ?? Theme.of(context).cardColor;
    final endColor = Theme.of(context).scaffoldBackgroundColor;

    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, builtChild) {
        final t = curved.value.clamp(0.0, 1.0);
        final currentRect = Rect.lerp(rect, targetRect, t)!;
        final radius = lerpDouble(sourceBorderRadius, 0, t)!;
        final contentOpacity = Curves.easeOut.transform(
          ((t - 0.06) / 0.44).clamp(0.0, 1.0),
        );
        final surfaceColor = Color.lerp(startColor, endColor, t)!;

        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.36 * t),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: currentRect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: ColoredBox(
                  color: surfaceColor,
                  child: Opacity(
                    opacity: contentOpacity,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: screenSize.width,
                        height: screenSize.height,
                        child: builtChild,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
