import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';

enum DashboardNavIcon { home, chart, fire, calendar, friends, user }

class DashboardBottomNavigationBar extends StatelessWidget {
  const DashboardBottomNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const destinations = [
    (icon: DashboardNavIcon.home, label: 'Home'),
    (icon: DashboardNavIcon.chart, label: 'Progress'),
    (icon: DashboardNavIcon.fire, label: 'Workout'),
    (icon: DashboardNavIcon.calendar, label: 'Plan'),
    (icon: DashboardNavIcon.friends, label: 'Friends'),
    (icon: DashboardNavIcon.user, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = math.max(20.0, MediaQuery.paddingOf(context).bottom);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final barHeight = 62 + math.max(0.0, textScale - 1) * 16;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? const Color(0xEB0A0A12) : const Color(0xE6FFFFFF),
            border: Border(top: BorderSide(color: colors.hairline)),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SizedBox(
              height: barHeight,
              child: Row(
                children: [
                  for (var index = 0; index < destinations.length; index++)
                    Expanded(
                      child: _DashboardNavItem(
                        icon: destinations[index].icon,
                        label: destinations[index].label,
                        selected: selectedIndex == index,
                        onTap: () => onDestinationSelected(index),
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

class _DashboardNavItem extends StatefulWidget {
  const _DashboardNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final DashboardNavIcon icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DashboardNavItem> createState() => _DashboardNavItemState();
}

class _DashboardNavItemState extends State<_DashboardNavItem> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final color = widget.selected ? colors.accent : colors.muted;
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      selected: widget.selected,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed ? .94 : 1,
        duration: const Duration(milliseconds: 120),
        child: InkWell(
          key: Key('dashboard-nav-${widget.label}'),
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onFocusChange: (value) => setState(() => _focused = value),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: _focused
                  ? Border.all(color: colors.accent, width: 2)
                  : null,
            ),
            padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: 22,
                  child: CustomPaint(
                    key: Key('dashboard-nav-icon-${widget.label}'),
                    painter: DashboardNavIconPainter(
                      widget.icon,
                      color,
                      filled:
                          widget.icon == DashboardNavIcon.fire &&
                          widget.selected,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: GymTypography.display(
                      fontSize: 12,
                      color: color,
                      fontWeight: FontWeight.w400,
                      letterSpacing: .48,
                      height: 1,
                    ),
                  ),
                ),
                if (widget.selected) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.accent,
                      boxShadow: [
                        BoxShadow(color: colors.accent, blurRadius: 4),
                      ],
                    ),
                  ),
                ],
              ],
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
    switch (icon) {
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
      case DashboardNavIcon.home:
        canvas.drawPath(
          Path()
            ..moveTo(3, 9)
            ..lineTo(12, 2)
            ..lineTo(21, 9)
            ..lineTo(21, 20)
            ..quadraticBezierTo(21, 22, 19, 22)
            ..lineTo(5, 22)
            ..quadraticBezierTo(3, 22, 3, 20)
            ..close(),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 22)
            ..lineTo(9, 12)
            ..lineTo(15, 12)
            ..lineTo(15, 22),
          stroke,
        );
      case DashboardNavIcon.chart:
        canvas.drawLine(const Offset(18, 20), const Offset(18, 10), stroke);
        canvas.drawLine(const Offset(12, 20), const Offset(12, 4), stroke);
        canvas.drawLine(const Offset(6, 20), const Offset(6, 14), stroke);
      case DashboardNavIcon.fire:
        final flame = Path()
          ..moveTo(8.5, 14.5)
          ..cubicTo(10, 14.5, 11, 13.4, 11, 12)
          ..cubicTo(11, 10.62, 10.5, 10, 10, 9)
          ..cubicTo(8.928, 6.857, 9.776, 4.946, 12, 3)
          ..cubicTo(12.5, 5.5, 14, 7.9, 16, 9.5)
          ..cubicTo(18, 11.1, 19, 13.5, 19, 15)
          ..cubicTo(19, 18.87, 15.87, 22, 12, 22)
          ..cubicTo(8.13, 22, 5, 18.87, 5, 15)
          ..cubicTo(5, 13.847, 5.433, 12.706, 6, 12)
          ..cubicTo(6, 13.38, 7.12, 14.5, 8.5, 14.5)
          ..close();
        if (filled) canvas.drawPath(flame, Paint()..color = color);
        canvas.drawPath(flame, stroke);
      case DashboardNavIcon.calendar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 5, 18, 16),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(16, 3), const Offset(16, 7), stroke);
        canvas.drawLine(const Offset(8, 3), const Offset(8, 7), stroke);
        canvas.drawLine(const Offset(3, 10), const Offset(21, 10), stroke);
        for (final point in const [
          Offset(8, 14),
          Offset(12, 14),
          Offset(16, 14),
          Offset(8, 17.5),
          Offset(12, 17.5),
        ]) {
          canvas.drawCircle(point, 1, Paint()..color = color);
        }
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
