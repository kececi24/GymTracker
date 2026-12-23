// Flutter port of the muscle map idea from react-native-body-highlighter (MIT).
// The shape data lives in muscle_paths.dart (male) and muscle_paths_female.dart (female).
// Keep LICENSE-react-native-body-highlighter.txt in your project and list it on
// your app's open source licenses screen.
//
// pubspec.yaml needs:  path_drawing: ^1.0.1

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import 'muscle_paths.dart';
import 'muscle_paths_female.dart';

enum BodySide { front, back }

enum BodyGender { male, female }

/// Local fallback colors. The app passes server-computed colors through
/// [MuscleMap.colorsBySlug] for its signed-in body map.
Color heatColor(
  num sets, {
  num max = 20,
  Color zero = const Color(0xFF3A3D42),
}) {
  if (sets <= 0) return zero;
  if (sets <= 5) return const Color(0xFFE5373A);
  if (sets <= 11) return const Color(0xFFD9D93A);
  return const Color(0xFF3FAE49);
}

/// Draws one side of the body. Pass a NEW map when your sets change so it repaints.
///
/// [setsBySlug] keys are the library's slugs, for example
/// 'chest', 'deltoids', 'biceps', 'triceps', 'forearm', 'abs', 'obliques',
/// 'trapezius', 'upper-back', 'lower-back', 'gluteal', 'quadriceps',
/// 'hamstring', 'calves'.
class MuscleMap extends StatefulWidget {
  const MuscleMap({
    super.key,
    required this.setsBySlug,
    this.side = BodySide.front,
    this.gender = BodyGender.male,
    this.maxSets = 20,
    this.zeroColor = const Color(0xFF3A3D42),
    this.colorsBySlug,
    this.onMuscleTap,
    this.tightBounds = false,
  });

  final Map<String, num> setsBySlug;
  final BodySide side;
  final BodyGender gender;
  final num maxSets;
  final Color zeroColor;

  /// Explicit colors from the account's server-computed body map statuses.
  final Map<String, Color>? colorsBySlug;
  final void Function(String slug)? onMuscleTap;

  /// Trims excess horizontal viewBox whitespace while keeping the full body
  /// height aligned across front and back views for side-by-side display.
  final bool tightBounds;

  @override
  State<MuscleMap> createState() => _MuscleMapState();
}

class _MuscleMapState extends State<MuscleMap> {
  // Parsing path strings is the slow part, so do it once per body for the whole app.
  static final Map<String, Map<String, List<Path>>> _cache = {};

  bool get _isFront => widget.side == BodySide.front;
  bool get _isMale => widget.gender == BodyGender.male;

  static const List<double> _tightMaleFrontBox = [46, 0, 636, 1448];
  static const List<double> _tightMaleBackBox = [766, 0, 636, 1448];
  static const List<double> _tightFemaleFrontBox = [-4, -4, 646, 1448];
  static const List<double> _tightFemaleBackBox = [820, -4, 646, 1448];

  /// [x, y, width, height] of the area to draw.
  List<double> get _box {
    if (widget.tightBounds) {
      return _isMale
          ? (_isFront ? _tightMaleFrontBox : _tightMaleBackBox)
          : (_isFront ? _tightFemaleFrontBox : _tightFemaleBackBox);
    }
    return _isMale
        ? (_isFront ? kMaleFrontBox : kMaleBackBox)
        : (_isFront ? kFemaleFrontBox : kFemaleBackBox);
  }

  Map<String, List<Path>> get _paths =>
      _cache.putIfAbsent('${widget.gender.name}-${widget.side.name}', () {
        final raw = _isMale
            ? (_isFront ? kMaleFrontPaths : kMaleBackPaths)
            : (_isFront ? kFemaleFrontPaths : kFemaleBackPaths);
        return {
          for (final e in raw.entries)
            e.key: e.value.map(parseSvgPathData).toList(),
        };
      });

  void _handleTap(Offset local, double scale) {
    final cb = widget.onMuscleTap;
    if (cb == null) return;
    final box = _box;
    final p = Offset(local.dx / scale + box[0], local.dy / scale + box[1]);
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
    final box = _box;
    return AspectRatio(
      aspectRatio: box[2] / box[3],
      child: LayoutBuilder(
        builder: (context, c) {
          final scale = c.maxWidth / box[2];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: widget.onMuscleTap == null
                ? null
                : (d) => _handleTap(d.localPosition, scale),
            child: CustomPaint(
              painter: _MusclePainter(
                _paths,
                widget.setsBySlug,
                box,
                widget.maxSets,
                widget.zeroColor,
                widget.colorsBySlug,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MusclePainter extends CustomPainter {
  _MusclePainter(
    this.paths,
    this.sets,
    this.box,
    this.maxSets,
    this.zero,
    this.colorsBySlug,
  );

  final Map<String, List<Path>> paths;
  final Map<String, num> sets;
  final List<double> box;
  final num maxSets;
  final Color zero;
  final Map<String, Color>? colorsBySlug;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / box[2]);
    canvas.translate(-box[0], -box[1]);
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    paths.forEach((slug, list) {
      paint.color = colorsBySlug == null
          ? heatColor(sets[slug] ?? 0, max: maxSets, zero: zero)
          : colorsBySlug![slug] ?? zero;
      for (final p in list) {
        canvas.drawPath(p, paint);
      }
    });
  }

  @override
  bool shouldRepaint(_MusclePainter old) =>
      old.sets != sets ||
      old.colorsBySlug != colorsBySlug ||
      !identical(old.paths, paths) ||
      old.maxSets != maxSets ||
      old.zero != zero ||
      old.box != box;
}
