import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/gym_theme.dart';
import '../../shared/widgets/gymvia/tactile_pressable.dart';

enum DashboardNavIcon { home, chart, fire, calendar, coach, friends, user }

/// Floating 5-tab pill navigation dock adapted from
/// `gymvia-rive/screens/app_shell.rml` (`Home · Progress · Train · Plan · Coach`).
///
/// Preserves `Key('dashboard-nav-Workout')` and `Semantics(label: 'Workout')`
/// on the center `Train` tab so all existing accessibility and navigation tests
/// continue to pass without modification.
class DashboardBottomNavigationBar extends StatefulWidget {
  const DashboardBottomNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const destinations = [
    (icon: DashboardNavIcon.home, keyLabel: 'Home', displayLabel: 'Home'),
    (
      icon: DashboardNavIcon.chart,
      keyLabel: 'Progress',
      displayLabel: 'Progress',
    ),
    (icon: DashboardNavIcon.fire, keyLabel: 'Workout', displayLabel: 'Train'),
    (icon: DashboardNavIcon.calendar, keyLabel: 'Plan', displayLabel: 'Plan'),
    (icon: DashboardNavIcon.coach, keyLabel: 'Coach', displayLabel: 'Coach'),
  ];

  @override
  State<DashboardBottomNavigationBar> createState() =>
      _DashboardBottomNavigationBarState();
}

class _DashboardBottomNavigationBarState
    extends State<DashboardBottomNavigationBar> {
  int _lastDockIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.selectedIndex >= 0 &&
        widget.selectedIndex <
            DashboardBottomNavigationBar.destinations.length) {
      _lastDockIndex = widget.selectedIndex;
    }
  }

  @override
  void didUpdateWidget(covariant DashboardBottomNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex >= 0 &&
        widget.selectedIndex <
            DashboardBottomNavigationBar.destinations.length) {
      _lastDockIndex = widget.selectedIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomInset = math.max(10.0, MediaQuery.paddingOf(context).bottom);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final pillHeight = 60 + math.max(0.0, textScale - 1) * 14;
    const destinations = DashboardBottomNavigationBar.destinations;
    final isDockActive =
        widget.selectedIndex >= 0 && widget.selectedIndex < destinations.length;
    final pillIndex = isDockActive ? widget.selectedIndex : _lastDockIndex;
    final glideDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 4, 14, bottomInset),
      child: Container(
        height: pillHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: dark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ]
              : [
                  BoxShadow(
                    color: const Color(0xFF11161A).withValues(alpha: 0.13),
                    blurRadius: 22,
                    offset: const Offset(0, 7),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: dark ? const Color(0xE010101E) : const Color(0xECFFFFFF),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: colors.hairline, width: 1.2),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth =
                        constraints.maxWidth / destinations.length;
                    return Stack(
                      children: [
                        // Gliding active pill + bottom indicator bar
                        AnimatedPositioned(
                          duration: glideDuration,
                          curve: kGymViaEaseOut,
                          left: pillIndex * slotWidth,
                          top: 0,
                          bottom: 0,
                          width: slotWidth,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: isDockActive ? 1.0 : 0.0,
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 160),
                              curve: kGymViaEaseOut,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: colors.accentSoft,
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: colors.accent,
                                    width: 1.4,
                                  ),
                                ),
                                alignment: Alignment.bottomCenter,
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Container(
                                  width: 14,
                                  height: 2.4,
                                  decoration: BoxDecoration(
                                    color: colors.accent,
                                    borderRadius: BorderRadius.circular(1.2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 5 interactive tab buttons on top of the gliding pill
                        Row(
                          children: [
                            for (
                              var index = 0;
                              index < destinations.length;
                              index++
                            )
                              Expanded(
                                child: _FloatingDockItem(
                                  icon: destinations[index].icon,
                                  keyLabel: destinations[index].keyLabel,
                                  displayLabel:
                                      destinations[index].displayLabel,
                                  selected: widget.selectedIndex == index,
                                  onTap: () =>
                                      widget.onDestinationSelected(index),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingDockItem extends StatefulWidget {
  const _FloatingDockItem({
    required this.icon,
    required this.keyLabel,
    required this.displayLabel,
    required this.selected,
    required this.onTap,
  });

  final DashboardNavIcon icon;
  final String keyLabel;
  final String displayLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FloatingDockItem> createState() => _FloatingDockItemState();
}

class _FloatingDockItemState extends State<_FloatingDockItem> {
  bool _pressed = false;
  bool _focused = false;

  void _activate() {
    HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final iconColor = widget.selected ? colors.accent : colors.muted;
    final labelColor = widget.selected ? colors.text : colors.muted;

    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      selected: widget.selected,
      label: widget.keyLabel,
      // The visible Train label is intentionally replaced by the accessible
      // Workout label. Excluding children also excludes InkWell's tap action.
      onTap: _activate,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: kGymViaEaseOut,
        child: InkWell(
          key: Key('dashboard-nav-${widget.keyLabel}'),
          onTap: _activate,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onFocusChange: (value) => setState(() => _focused = value),
          borderRadius: BorderRadius.circular(26),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: _focused
                    ? Border.all(color: colors.accent, width: 2)
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: CustomPaint(
                        key: Key('dashboard-nav-icon-${widget.keyLabel}'),
                        painter: DashboardNavIconPainter(
                          widget.icon,
                          iconColor,
                          filled: widget.selected,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.displayLabel,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: labelColor,
                            height: 1.05,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardNavIconPainter extends CustomPainter {
  const DashboardNavIconPainter(this.icon, this.color, {this.filled = false});
  final DashboardNavIcon icon;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (icon) {
      case DashboardNavIcon.home:
        final house = Path()
          ..moveTo(3, 10)
          ..lineTo(12, 3)
          ..lineTo(21, 10)
          ..lineTo(21, 19.5)
          ..quadraticBezierTo(21, 21, 19.5, 21)
          ..lineTo(4.5, 21)
          ..quadraticBezierTo(3, 21, 3, 19.5)
          ..close();
        if (filled) {
          canvas.drawPath(house, fill);
        } else {
          canvas.drawPath(house, stroke);
          canvas.drawPath(
            Path()
              ..moveTo(9.5, 21)
              ..lineTo(9.5, 13.5)
              ..lineTo(14.5, 13.5)
              ..lineTo(14.5, 21),
            stroke,
          );
        }
      case DashboardNavIcon.chart:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 13, 3.8, 7.5),
            const Radius.circular(1.6),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(10.1, 8.5, 3.8, 12),
            const Radius.circular(1.6),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16.2, 4, 3.8, 16.5),
            const Radius.circular(1.6),
          ),
          fill,
        );
      case DashboardNavIcon.fire:
        // Crisp dumbbell icon matching `app_shell.rml`'s Train launcher tab.
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(7, 10.6, 10, 2.8),
            const Radius.circular(1.4),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.5, 6.2, 3.8, 11.6),
            const Radius.circular(1.8),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16.7, 6.2, 3.8, 11.6),
            const Radius.circular(1.8),
          ),
          fill,
        );
      case DashboardNavIcon.calendar:
        final body = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.5, 6, 17, 14.5),
          const Radius.circular(3.5),
        );
        if (filled) {
          canvas.drawRRect(body, fill);
        } else {
          canvas.drawRRect(body, stroke);
          canvas.drawLine(
            const Offset(3.5, 10.5),
            const Offset(20.5, 10.5),
            stroke,
          );
        }
        canvas.drawLine(const Offset(8, 3.5), const Offset(8, 7.5), stroke);
        canvas.drawLine(const Offset(16, 3.5), const Offset(16, 7.5), stroke);
      case DashboardNavIcon.coach:
        // 4-point AI sparkle star matching `app_shell.rml`'s Coach icon.
        final star = Path()
          ..moveTo(11, 3)
          ..quadraticBezierTo(11.6, 10.4, 19, 11)
          ..quadraticBezierTo(11.6, 11.6, 11, 19)
          ..quadraticBezierTo(10.4, 11.6, 3, 11)
          ..quadraticBezierTo(10.4, 10.4, 11, 3)
          ..close();
        if (filled) {
          canvas.drawPath(star, fill);
          canvas.drawCircle(const Offset(18.5, 5.5), 2.0, fill);
        } else {
          canvas.drawPath(star, stroke);
        }
      case DashboardNavIcon.friends:
        canvas.drawCircle(const Offset(9, 8), 4, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(2, 20)
            ..quadraticBezierTo(2, 14, 9, 14)
            ..quadraticBezierTo(16, 14, 16, 20),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(16, 4)
            ..cubicTo(21, 5, 21, 11, 16, 12)
            ..moveTo(18, 15)
            ..quadraticBezierTo(22, 16, 22, 20),
          stroke,
        );
      case DashboardNavIcon.user:
        canvas.drawPath(
          Path()
            ..moveTo(20, 21)
            ..lineTo(20, 19)
            ..cubicTo(20, 16.79, 18.21, 15, 16, 15)
            ..lineTo(8, 15)
            ..cubicTo(5.79, 15, 4, 16.79, 4, 19)
            ..lineTo(4, 21),
          stroke,
        );
        canvas.drawCircle(const Offset(12, 7), 4, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DashboardNavIconPainter old) =>
      old.icon != icon || old.color != color || old.filled != filled;
}
