import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../../core/storage/collage_export.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gimo_mascot_view.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'studio_route_owner.dart';
import 'transformation_photo_formatter.dart';

/// Opens the pixel-faithful Share Transformation Poster modal (`06_share_poster_modal.png`):
///   - Floating dark obsidian card (`#0C1216`, glowing accent border)
///   - Header (`GymVia Transformation` + `XX DAYS` pill)
///   - Side-by-side Before/After dark frames with bottom metrics
///   - Bordered 3-metric delta strip (`BODY FAT` | `WEIGHT` | `FAT LOST`)
///   - Mini circular [GimoMascotView] + `"Consistency beats everything."` + `GYMVIA`
///   - Floating `Save Collage Card` (solid green) + `Close` (white) pills underneath.
Future<String?> showTransformationSharePosterSheet(
  BuildContext context, {
  required StudioRouteOwner routes,
  required List<TransformationPhoto> pair,
  required String poseLabel,
  required bool imperial,
  required bool latestFirst,
  required bool aligned,
  required TransformationLighting lighting,
}) => showDialog<String>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.62),
  builder: (ctx) => routes.guard(
    ctx,
    _TransformationSharePosterDialog(
      routes: routes,
      pair: pair,
      poseLabel: poseLabel,
      imperial: imperial,
      latestFirst: latestFirst,
      aligned: aligned,
      lighting: lighting,
    ),
  ),
);

class _TransformationSharePosterDialog extends StatefulWidget {
  const _TransformationSharePosterDialog({
    required this.routes,
    required this.pair,
    required this.poseLabel,
    required this.imperial,
    required this.latestFirst,
    required this.aligned,
    required this.lighting,
  });

  final StudioRouteOwner routes;
  final List<TransformationPhoto> pair;
  final String poseLabel;
  final bool imperial;
  final bool latestFirst;
  final bool aligned;
  final TransformationLighting lighting;

  @override
  State<_TransformationSharePosterDialog> createState() =>
      _TransformationSharePosterDialogState();
}

class _TransformationSharePosterDialogState
    extends State<_TransformationSharePosterDialog> {
  final _posterKey = GlobalKey();
  bool _exporting = false;
  String? _status;

  bool get _isActiveRoute =>
      widget.routes.active && ModalRoute.of(context)?.isCurrent == true;

  Future<void> _savePosterPng() async {
    if (_exporting || !widget.routes.active) return;
    if (widget.pair.any((p) => p.imageBytes == null)) {
      setState(() => _status = 'Add both photos before saving a collage card.');
      return;
    }
    setState(() {
      _exporting = true;
      _status = null;
    });
    try {
      final boundary =
          _posterKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Poster is not ready.');
      final image = await boundary.toImage(pixelRatio: 3);
      final ByteData? data;
      try {
        data = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (data == null) throw StateError('Could not encode poster.');
      if (!mounted || !_isActiveRoute) return;
      final notice = await saveCollage(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (!mounted || !_isActiveRoute) return;
      Navigator.of(context).pop(notice);
    } catch (_) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _status = 'Could not export these photos. Try uploading them again.';
        });
      }
    }
  }

  Future<void> _copySummary() async {
    if (!widget.routes.active) return;
    final pair = widget.pair;
    if (!pair.every((photo) => photo.isSaved)) {
      setState(() => _status = 'Add both check-ins before copying a summary.');
      return;
    }
    final days = photoCalendarDaysBetween(pair[0].date, pair[1].date);
    final details = <String>[];
    if (pair.every((photo) => photo.weight > 0)) {
      final delta = weightForDisplay(
        pair[1].weight - pair[0].weight,
        imperial: widget.imperial,
      );
      details.add(
        '${formatSignedPhotoNumber(delta)} ${weightUnit(imperial: widget.imperial)}',
      );
    }
    if (pair.every((photo) => photo.fat > 0)) {
      details.add(
        '${formatSignedPhotoNumber(pair[1].fat - pair[0].fat)} percentage points in body fat',
      );
    }
    await Clipboard.setData(
      ClipboardData(
        text:
            'My GymVia ${widget.poseLabel} transformation over $days days${details.isEmpty ? '.' : ': ${details.join(', ')}.'}',
      ),
    );
    if (!mounted || !_isActiveRoute) return;
    Navigator.of(context).pop('Progress summary copied.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final firstIndex = widget.latestFirst ? 1 : 0;
    final secondIndex = 1 - firstIndex;
    final before = widget.pair[0];
    final after = widget.pair[1];
    final hasPair = before.isSaved && after.isSaved;
    final days = photoCalendarDaysBetween(before.date, after.date);
    final unit = weightUnit(imperial: widget.imperial);
    final hasWeight = hasPair && before.weight > 0 && after.weight > 0;
    final hasFat = hasPair && before.fat > 0 && after.fat > 0;
    final weightDelta = hasWeight
        ? weightForDisplay(
            after.weight - before.weight,
            imperial: widget.imperial,
          )
        : 0.0;
    final fatDelta = hasFat ? after.fat - before.fat : 0.0;
    final fatLost = hasWeight && hasFat
        ? weightForDisplay(
            (before.weight * before.fat - after.weight * after.fat) / 100.0,
            imperial: widget.imperial,
          )
        : null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      elevation: 0,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dark Obsidian Exportable Poster Card (06_share_poster_modal.png)
            RepaintBoundary(
              key: _posterKey,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C1216),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: c.accent.withValues(alpha: 0.8),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.accent.withValues(alpha: 0.22),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'GymVia Transformation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            hasPair
                                ? '$days DAYS'
                                : widget.poseLabel.toUpperCase(),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 215,
                      child: Row(
                        children: [
                          Expanded(
                            child: _PosterSlot(
                              photo: widget.pair[firstIndex],
                              isAfter: firstIndex == 1,
                              imperial: widget.imperial,
                              aligned: widget.aligned,
                              lighting: widget.lighting,
                              accent: c.accent,
                              accentBright: c.accentBright,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PosterSlot(
                              photo: widget.pair[secondIndex],
                              isAfter: secondIndex == 1,
                              imperial: widget.imperial,
                              aligned: widget.aligned,
                              lighting: widget.lighting,
                              accent: c.accent,
                              accentBright: c.accentBright,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Bordered 3-Metric Stat Bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A1412),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: c.accent.withValues(alpha: 0.7),
                          width: 1.3,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _PosterStat(
                              value: hasFat
                                  ? '${formatSignedPhotoNumber(fatDelta)} pp'
                                  : '—',
                              label: 'BODY FAT',
                              valueColor: c.accentBright,
                            ),
                          ),
                          Expanded(
                            child: _PosterStat(
                              value: hasWeight
                                  ? '${formatSignedPhotoNumber(weightDelta)} $unit'
                                  : '—',
                              label: 'WEIGHT',
                              valueColor: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: _PosterStat(
                              value: fatLost != null
                                  ? '${formatPhotoNumber(fatLost.abs())} $unit'
                                  : '—',
                              label: fatLost != null && fatLost < 0
                                  ? 'FAT GAIN'
                                  : 'FAT LOST',
                              valueColor: const Color(0xFFFCD34D),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Bottom Mascot Tagline Row
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c.accent,
                            shape: BoxShape.circle,
                          ),
                          child: const ClipOval(
                            child: Center(
                              child: GimoMascotView(
                                pose: GimoPose.flex,
                                size: 32,
                                semanticLabel: 'Gimo badge',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text(
                            'Consistency beats everything.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'GYMVIA',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: c.accentBright,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 10),
              Text(
                _status!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.accentBright,
                ),
              ),
            ],
            const SizedBox(height: 14),
            // Floating Bottom Pills: Save Collage Card (green) + Close (white)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TactilePressable(
                    onTap: _exporting ? null : _savePosterPng,
                    haptic: TactileHaptic.medium,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _exporting ? 'Saving...' : 'Save Collage Card',
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: TactilePressable(
                    onTap: () => Navigator.of(context).pop(),
                    haptic: TactileHaptic.selection,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Close',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF11161A),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: _copySummary,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white.withValues(alpha: 0.85),
                ),
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text(
                  'Copy text summary',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterSlot extends StatelessWidget {
  const _PosterSlot({
    required this.photo,
    required this.isAfter,
    required this.imperial,
    required this.aligned,
    required this.lighting,
    required this.accent,
    required this.accentBright,
  });

  final TransformationPhoto photo;
  final bool isAfter;
  final bool imperial;
  final bool aligned;
  final TransformationLighting lighting;
  final Color accent;
  final Color accentBright;

  @override
  Widget build(BuildContext context) {
    final bytes = photo.imageBytes;
    final filter = lighting.colorFilter;
    final unit = weightUnit(imperial: imperial);

    Widget media = bytes != null
        ? Transform.scale(
            scale: aligned ? 1.06 : 1.0,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              alignment: aligned ? const Alignment(0, -0.15) : Alignment.center,
            ),
          )
        : Container(
            color: isAfter ? const Color(0xFF10241D) : const Color(0xFF18222C),
            child: const Center(
              child: Icon(
                Icons.person_outline_rounded,
                color: Color(0x55FFFFFF),
                size: 46,
              ),
            ),
          );
    if (filter != null && bytes != null) {
      media = ColorFiltered(colorFilter: filter, child: media);
    }

    final parts = <String>[
      if (photo.isSaved && photo.weight > 0)
        '${formatWeightNumber(weightForDisplay(photo.weight, imperial: imperial), decimals: 1)} $unit',
      if (photo.isSaved && photo.fat > 0) '${formatPhotoNumber(photo.fat)}%',
    ];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isAfter ? const Color(0xFF10241D) : const Color(0xFF18222C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isAfter
              ? accent.withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.14),
          width: 1.2,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          media,
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Colors.transparent,
                  Color(0xD8000000),
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Positioned(
            top: 9,
            left: 0,
            right: 0,
            child: Text(
              isAfter ? 'AFTER' : 'BEFORE',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: isAfter ? accentBright : const Color(0xFFAAB4BE),
              ),
            ),
          ),
          if (parts.isNotEmpty)
            Positioned(
              left: 6,
              right: 6,
              bottom: 10,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  parts.join(' · '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isAfter ? accentBright : Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PosterStat extends StatelessWidget {
  const _PosterStat({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: Color(0xFF96A4AE),
            ),
          ),
        ),
      ],
    );
  }
}
