import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Opens the bottom detail panel used by Home cards and Progress summaries.
Future<void> showHomeWidgetDetailSheet(
  BuildContext context, {
  required WidgetBuilder builder,
  required double preferredHeight,
  Key backdropKey = const Key('home-detail-backdrop'),
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Dismiss details',
  barrierColor: Colors.transparent,
  transitionDuration: const Duration(milliseconds: 300),
  pageBuilder: (routeContext, animation, secondaryAnimation) {
    final dark = Theme.of(routeContext).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final progress = MediaQuery.disableAnimationsOf(context)
            ? 1.0
            : Curves.easeOutCubic.transform(animation.value);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: backdropKey,
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(routeContext).pop(),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 5 * progress,
                    sigmaY: 5 * progress,
                  ),
                  child: ColoredBox(
                    color: Colors.black.withValues(
                      alpha: (dark ? .42 : .30) * progress,
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Transform.translate(
                offset: Offset(
                  0,
                  MediaQuery.sizeOf(context).height * (1 - progress),
                ),
                child: SizedBox(
                  height: math.min(
                    MediaQuery.sizeOf(context).height * .74,
                    preferredHeight,
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: builder(routeContext),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  },
);
