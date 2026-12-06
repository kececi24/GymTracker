// Flutter port of the muscle map idea from react-native-body-highlighter (MIT).
// The shape data lives in muscle_paths.dart. Keep LICENSE-react-native-body-highlighter.txt
// in your project and list it on your app's open source licenses screen.
//
// pubspec.yaml needs:  path_drawing: ^1.0.1

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import 'muscle_paths.dart';

enum BodySide { front, back }

/// 0 sets = [zero], then green -> yellow -> orange -> red up to [max] sets.
Color heatColor(
  num sets, {
  num max = 20,
  Color zero = const Color(0xFF3A3D42),
}) {
  if (sets <= 0) return zero;
  const stops = [
    Color(0xFF3FAE49),
    Color(0xFFD9D93A),
    Color(0xFFF08A24),
    Color(0xFFE5373A),
  ];
  final x = (sets / max).clamp(0.0, 1.0) * (stops.length - 1);
  final i = x.floor().clamp(0, stops.length - 2);
  return Color.lerp(stops[i], stops[i + 1], x - i)!;
}

/// Draws one side of the body. Pass a NEW map when your sets change so it repaints.
///
/// [setsBySlug] keys are the slugs in muscle_paths.dart, for example
/// 'chest', 'deltoids', 'biceps', 'triceps', 'forearm', 'abs', 'obliques',
/// 'trapezius', 'upper-back', 'lower-back', 'gluteal', 'quadriceps',
/// 'hamstring', 'calves'.
class MuscleMap extends StatefulWidget {
  const MuscleMap({
    super.key,
    required this.setsBySlug,
    this.side = BodySide.front,
    this.maxSets = 20,
    this.zeroColor = const Color(0xFF3A3D42),
    this.onMuscleTap,
  });

  final Map<String, num> setsBySlug;
  final BodySide side;
  final num maxSets;
  final Color zeroColor;
  final void Function(String slug)? onMuscleTap;

  @override
  State<MuscleMap> createState() => _MuscleMapState();
}

class _MuscleMapState extends State<MuscleMap> {
  // Parsing path strings is the slow part, so do it once for the whole app.
  static final Map<BodySide, Map<String, List<Path>>> _cache = {};

  Map<String, List<Path>> get _paths => _cache.putIfAbsent(widget.side, () {
        final raw = widget.side == BodySide.front ? kFrontPaths : kBackPaths;
        return {
          for (final e in raw.entries) e.key: e.value.map(parseSvgPathData).toList(),
        };
      });

  void _handleTap(Offset local, double scale) {
    final cb = widget.onMuscleTap;
    if (cb == null) return;
    final x = widget.side == BodySide.back ? kViewW : 0.0;
    final p = Offset(local.dx / scale + x, local.dy / scale);
    // Last drawn is on top, so check from the end.
    for (final e in _paths.entries.toList().reversed) {
      if (e.value.any((path) => path.contains(p))) {
        cb(e.key);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: kViewW / kViewH,
      child: LayoutBuilder(builder: (context, c) {
        final scale = c.maxWidth / kViewW;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _handleTap(d.localPosition, scale),
          child: CustomPaint(
            painter: _MusclePainter(
              _paths,
              widget.setsBySlug,
              widget.side,
              widget.maxSets,
              widget.zeroColor,
            ),
          ),
        );
      }),
    );
  }
}

class _MusclePainter extends CustomPainter {
  _MusclePainter(this.paths, this.sets, this.side, this.maxSets, this.zero);

  final Map<String, List<Path>> paths;
  final Map<String, num> sets;
  final BodySide side;
  final num maxSets;
  final Color zero;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / kViewW);
    if (side == BodySide.back) canvas.translate(-kViewW, 0);
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    paths.forEach((slug, list) {
      paint.color = heatColor(sets[slug] ?? 0, max: maxSets, zero: zero);
      for (final p in list) {
        canvas.drawPath(p, paint);
      }
    });
  }

  @override
  bool shouldRepaint(_MusclePainter old) =>
      old.sets != sets ||
      old.side != side ||
      old.maxSets != maxSets ||
      old.zero != zero;
}
