import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../../core/storage/collage_export.dart';
import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/gymvia_delta_badge.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

/// Opens the Share Transformation Poster modal (`06_share_poster_modal.png`)
/// with a live exportable Before/After poster preview, 1-tap PNG download,
/// and 1-tap clipboard progress summary.
Future<String?> showTransformationSharePosterSheet(
  BuildContext context, {
  required List<TransformationPhoto> pair,
  required String poseLabel,
  required bool imperial,
  required bool latestFirst,
  required bool aligned,
  required TransformationLighting lighting,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _TransformationSharePosterSheet(
    pair: pair,
    poseLabel: poseLabel,
    imperial: imperial,
    latestFirst: latestFirst,
    aligned: aligned,
    lighting: lighting,
  ),
);

class _TransformationSharePosterSheet extends StatefulWidget {
  const _TransformationSharePosterSheet({
    required this.pair,
    required this.poseLabel,
    required this.imperial,
    required this.latestFirst,
    required this.aligned,
    required this.lighting,
  });

  final List<TransformationPhoto> pair;
  final String poseLabel;
  final bool imperial;
  final bool latestFirst;
  final bool aligned;
  final TransformationLighting lighting;

  @override
  State<_TransformationSharePosterSheet> createState() =>
      _TransformationSharePosterSheetState();
}

class _TransformationSharePosterSheetState
    extends State<_TransformationSharePosterSheet> {
  final _posterKey = GlobalKey();
  bool _exporting = false;
  String? _status;

  Future<void> _savePosterPng() async {
    if (_exporting) return;
    if (widget.pair.any((p) => p.imageBytes == null)) {
      setState(() => _status = 'Add both photos before saving a poster PNG.');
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
      final notice = await saveCollage(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (!mounted) return;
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
    final pair = widget.pair;
    if (!pair.every((photo) => photo.isSaved)) {
      setState(() => _status = 'Add both check-ins before copying a summary.');
      return;
    }
    final days = pair[1].date.difference(pair[0].date).inDays.abs();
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
        '${formatSignedPhotoNumber(pair[1].fat - pair[0].fat)}% body fat',
      );
    }
    await Clipboard.setData(
      ClipboardData(
        text:
            'My GymVia ${widget.poseLabel} transformation over $days days${details.isEmpty ? '.' : ': ${details.join(', ')}.'}',
      ),
    );
    if (!mounted) return;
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
    final days = after.date.difference(before.date).inDays.abs();
    final unit = weightUnit(imperial: widget.imperial);
    final hasWeight = before.weight > 0 && after.weight > 0;
    final hasFat = before.fat > 0 && after.fat > 0;
    final weightDelta = hasWeight
        ? weightForDisplay(
            after.weight - before.weight,
            imperial: widget.imperial,
          )
        : 0.0;
    final fatDelta = hasFat ? after.fat - before.fat : 0.0;
    final estFatDelta = hasWeight && hasFat
        ? weightForDisplay(
            (after.weight * after.fat - before.weight * before.fat) / 100.0,
            imperial: widget.imperial,
          )
        : null;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: c.hairline, width: 1.2),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Share Transformation',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                        color: c.text,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close share sheet',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Exportable Poster Preview
              RepaintBoundary(
                key: _posterKey,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        c.accentDeep,
                        const Color(0xFF0E1418),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: c.accent.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Image.asset(
                              'assets/images/biceps_logo.webp',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.fitness_center_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'GymVia',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const Spacer(),
                          GymViaDeltaBadge(
                            label: widget.poseLabel.toUpperCase(),
                            tone: GymViaBadgeTone.solidAccent,
                            fontSize: 9.5,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 210,
                        child: Row(
                          children: [
                            Expanded(
                              child: _PosterSlot(
                                photo: widget.pair[firstIndex],
                                label: firstIndex == 0 ? 'BEFORE' : 'AFTER',
                                aligned: widget.aligned,
                                lighting: widget.lighting,
                                accent: c.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PosterSlot(
                                photo: widget.pair[secondIndex],
                                label: secondIndex == 0 ? 'BEFORE' : 'AFTER',
                                aligned: widget.aligned,
                                lighting: widget.lighting,
                                accent: c.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: hasPair
                            ? Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _PosterStat(
                                    label: 'SPAN',
                                    value: '${days}d',
                                  ),
                                  if (hasWeight)
                                    _PosterStat(
                                      label: 'WEIGHT',
                                      value:
                                          '${formatSignedPhotoNumber(weightDelta)} $unit',
                                    ),
                                  if (hasFat)
                                    _PosterStat(
                                      label: 'BODY FAT',
                                      value:
                                          '${formatSignedPhotoNumber(fatDelta)}%',
                                      highlight: fatDelta < 0
                                          ? c.accentBright
                                          : null,
                                    ),
                                  if (estFatDelta != null)
                                    _PosterStat(
                                      label: 'EST. FAT',
                                      value:
                                          '${formatSignedPhotoNumber(estFatDelta)} $unit',
                                    ),
                                ],
                              )
                            : const Text(
                                'Add both check-ins to populate live transformation stats.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  color: Color(0xFFD4D4DF),
                                ),
                              ),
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
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TactilePressable(
                      onTap: _exporting ? null : _savePosterPng,
                      haptic: TactileHaptic.medium,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _exporting
                                  ? Icons.hourglass_top_rounded
                                  : Icons.download_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _exporting ? 'Saving...' : 'Save Poster PNG',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactilePressable(
                      onTap: _copySummary,
                      haptic: TactileHaptic.light,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: c.accentHairline,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.copy_rounded,
                              size: 16,
                              color: c.accent,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Copy Summary',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PosterSlot extends StatelessWidget {
  const _PosterSlot({
    required this.photo,
    required this.label,
    required this.aligned,
    required this.lighting,
    required this.accent,
  });

  final TransformationPhoto photo;
  final String label;
  final bool aligned;
  final TransformationLighting lighting;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final bytes = photo.imageBytes;
    final filter = lighting.colorFilter;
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
            color: Colors.white.withValues(alpha: 0.08),
            child: const Center(
              child: Icon(
                Icons.add_a_photo_outlined,
                color: Color(0x88FFFFFF),
                size: 28,
              ),
            ),
          );
    if (filter != null && bytes != null) {
      media = ColorFiltered(colorFilter: filter, child: media);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          media,
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x55000000), Colors.transparent, Color(0xCC000000)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: label == 'AFTER' ? accent : Colors.white,
                ),
              ),
            ),
          ),
          if (photo.isSaved)
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Text(
                formatShortPhotoDate(photo.date),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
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
    required this.label,
    required this.value,
    this.highlight,
  });

  final String label;
  final String value;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: Color(0xFFAAB4BE),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: highlight ?? Colors.white,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
