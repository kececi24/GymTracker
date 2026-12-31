import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

/// Interactive Before/After comparison stage supporting:
///   - Side-by-Side cards with centered `<->` Swap button, tap-anywhere editing,
///     and crisp empty upload prompts (`01_side_by_side_front.png`, `05_empty_upload_state.png`).
///   - Direct drag-to-reveal Curtain Slider with `< >` handle, 5 quick-snap stops,
///     and 1-tap animated `Sweep` (`03_curtain_reveal.png`).
///   - Theme-synced `Align` 3×2 crosshair reticle and 3-preset `Lighting` filters.
class TransformationPhotoComparison extends StatefulWidget {
  const TransformationPhotoComparison({
    required this.photos,
    required this.pose,
    required this.latestFirst,
    required this.showSlider,
    required this.aligned,
    required this.split,
    required this.lighting,
    required this.onSplitChanged,
    required this.onSwapOrder,
    required this.onEdit,
    this.imperial = false,
    super.key,
  });

  final List<TransformationPhoto> photos;
  final String pose;
  final bool latestFirst;
  final bool showSlider;
  final bool aligned;
  final double split;
  final TransformationLighting lighting;
  final ValueChanged<double> onSplitChanged;
  final VoidCallback onSwapOrder;
  final ValueChanged<int> onEdit;
  final bool imperial;

  @override
  State<TransformationPhotoComparison> createState() =>
      _TransformationPhotoComparisonState();
}

class _TransformationPhotoComparisonState
    extends State<TransformationPhotoComparison>
    with SingleTickerProviderStateMixin {
  static const _stops = <double>[0, 25, 50, 75, 100];

  late final AnimationController _sweepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final Animation<double> _sweepAnimation = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 50.0, end: 8.0).chain(
        CurveTween(curve: kGymViaEaseOut),
      ),
      weight: 22,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 8.0, end: 92.0).chain(
        CurveTween(curve: Curves.easeInOutCubic),
      ),
      weight: 48,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 92.0, end: 50.0).chain(
        CurveTween(curve: kGymViaEaseOut),
      ),
      weight: 30,
    ),
  ]).animate(_sweepController);

  @override
  void initState() {
    super.initState();
    _sweepController.addListener(() {
      if (_sweepController.isAnimating) {
        widget.onSplitChanged(_sweepAnimation.value);
      }
    });
    _sweepController.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (mounted) setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(covariant TransformationPhotoComparison oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.showSlider && _sweepController.isAnimating) {
      _sweepController.stop();
    }
  }

  @override
  void dispose() {
    _sweepController.dispose();
    super.dispose();
  }

  void _toggleSweep() {
    HapticFeedback.lightImpact();
    if (_sweepController.isAnimating) {
      _sweepController.stop();
      setState(() {});
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onSplitChanged(50);
      return;
    }
    _sweepController.forward(from: 0);
    setState(() {});
  }

  void _scrubFromLocalDx(double dx, double width) {
    if (width <= 0) return;
    if (_sweepController.isAnimating) {
      _sweepController.stop();
      setState(() {});
    }
    final next = ((dx / width) * 100).clamp(0.0, 100.0);
    widget.onSplitChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final firstIndex = widget.latestFirst ? 1 : 0;
    final secondIndex = 1 - firstIndex;
    if (widget.showSlider) {
      return _buildCurtainReveal(context, firstIndex, secondIndex);
    }
    return _buildSideBySide(context, firstIndex, secondIndex);
  }

  Widget _buildSideBySide(
    BuildContext context,
    int firstIndex,
    int secondIndex,
  ) {
    final c = context.gym;
    return Stack(
      alignment: Alignment.center,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _photoCard(
                context,
                widget.photos[firstIndex],
                firstIndex,
                height: 292,
                isAfterAccent: firstIndex == 1,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _photoCard(
                context,
                widget.photos[secondIndex],
                secondIndex,
                height: 292,
                isAfterAccent: secondIndex == 1,
              ),
            ),
          ],
        ),
        // Centered circular Swap (<->) button matching 01_side_by_side_front.png
        TactilePressable(
          key: const Key('transformation-swap-order'),
          onTap: widget.onSwapOrder,
          haptic: TactileHaptic.selection,
          semanticLabel: 'Swap before and after order',
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.accent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF11161A).withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.swap_horiz_rounded,
                  size: 19,
                  color: c.accent,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _photoCard(
    BuildContext context,
    TransformationPhoto photo,
    int index, {
    required double height,
    bool isAfterAccent = false,
    bool interactive = true,
  }) {
    final c = context.gym;
    final imageBytes = photo.imageBytes;
    final hasImage = imageBytes != null;
    final filter = widget.lighting.colorFilter;
    final unit = weightUnit(imperial: widget.imperial);

    Widget media;
    if (hasImage) {
      media = Transform.scale(
        scale: widget.aligned ? 1.06 : 1.0,
        child: Image.memory(
          imageBytes,
          fit: BoxFit.cover,
          alignment: widget.aligned ? const Alignment(0, -0.15) : Alignment.center,
        ),
      );
      if (filter != null) {
        media = ColorFiltered(colorFilter: filter, child: media);
      }
    } else {
      media = ColoredBox(
        color: c.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.accentHairline, width: 1.3),
                  ),
                  child: Icon(
                    Icons.add_a_photo_outlined,
                    size: 24,
                    color: c.accent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Add ${widget.pose.toLowerCase()} photo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap to upload & log stats',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final borderColor = isAfterAccent && photo.isSaved
        ? c.accentHairline
        : c.hairline;

    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(
          color: borderColor,
          width: isAfterAccent && photo.isSaved ? 1.4 : 1.2,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (interactive)
            GestureDetector(
              key: ValueKey('transformation-photo-slot-$index'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                widget.onEdit(index);
              },
              child: media,
            )
          else
            media,
          // Scrim only when image or saved stats exist so empty state stays bright & clean
          if (hasImage || photo.isSaved)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x52000000),
                      Colors.transparent,
                      Color(0xE0000000),
                    ],
                    stops: [0, 0.42, 1],
                  ),
                ),
              ),
            ),
          if (widget.aligned)
            IgnorePointer(child: _AlignReticleOverlay(color: c.accent)),
          // Top-left BEFORE / AFTER pill
          Positioned(
            top: 10,
            left: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xCC0D1216),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isAfterAccent
                        ? c.accent.withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isAfterAccent) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: c.accentBright,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      index == 0 ? 'BEFORE' : 'AFTER',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Top-right accessible 48x48 Edit photo button (preserved contract)
          if (interactive)
            Positioned(
              top: 4,
              right: 4,
              child: Semantics(
                button: true,
                container: true,
                excludeSemantics: true,
                label: 'Edit photo',
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onEdit(index);
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xCC0D1216),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 15,
                          color: c.accentBright,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Bottom stats scrim overlay
          if (photo.isSaved)
            Positioned(
              left: 11,
              right: 11,
              bottom: 11,
              child: IgnorePointer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatShortPhotoDate(photo.date),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD6DDE3),
                      ),
                    ),
                    if (photo.weight > 0) ...[
                      const SizedBox(height: 1),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: formatWeightNumber(
                                weightForDisplay(
                                  photo.weight,
                                  imperial: widget.imperial,
                                ),
                                decimals: widget.imperial ? 1 : 1,
                              ),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            TextSpan(
                              text: ' $unit',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFD6DDE3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (photo.fat > 0 || photo.score > 0) ...[
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (photo.fat > 0)
                            _DarkStatChip(
                              label: '${formatPhotoNumber(photo.fat)}% BF',
                              highlight: isAfterAccent ? c.accentBright : null,
                            ),
                          if (photo.score > 0)
                            _DarkStatChip(label: 'Score ${photo.score}'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCurtainReveal(
    BuildContext context,
    int firstIndex,
    int secondIndex,
  ) {
    final c = context.gym;
    final leftPhoto = widget.photos[firstIndex];
    final rightPhoto = widget.photos[secondIndex];
    final sweeping = _sweepController.isAnimating;

    String badgeText(TransformationPhoto p, int slotIdx) {
      final tag = slotIdx == 0 ? 'BEFORE' : 'AFTER';
      if (p.isSaved && p.fat > 0) {
        return '$tag · ${formatPhotoNumber(p.fat)}% BF';
      }
      if (p.isSaved) return '$tag · ${formatShortPhotoDate(p.date)}';
      return tag;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 332,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final dividerX = (width * widget.split / 100).clamp(0.0, width);
              return GestureDetector(
                key: const Key('transformation-curtain-stage'),
                onHorizontalDragStart: (d) =>
                    _scrubFromLocalDx(d.localPosition.dx, width),
                onHorizontalDragUpdate: (d) =>
                    _scrubFromLocalDx(d.localPosition.dx, width),
                onTapDown: (d) =>
                    _scrubFromLocalDx(d.localPosition.dx, width),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      // Full-frame AFTER (right) image underneath
                      Positioned.fill(
                        child: _photoCard(
                          context,
                          rightPhoto,
                          secondIndex,
                          height: 332,
                          isAfterAccent: secondIndex == 1,
                          interactive: false,
                        ),
                      ),
                      // Clipped BEFORE (left) image on top
                      Positioned.fill(
                        child: ClipRect(
                          clipper: _SplitClipper(widget.split / 100),
                          child: _photoCard(
                            context,
                            leftPhoto,
                            firstIndex,
                            height: 332,
                            isAfterAccent: firstIndex == 1,
                            interactive: false,
                          ),
                        ),
                      ),
                      // Single-line top BEFORE & AFTER frosted badges
                      Positioned(
                        top: 10,
                        left: 10,
                        child: IgnorePointer(
                          child: _CurtainTagPill(
                            text: badgeText(leftPhoto, firstIndex),
                            accentDot: firstIndex == 1 ? c.accentBright : null,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: IgnorePointer(
                          child: _CurtainTagPill(
                            text: badgeText(rightPhoto, secondIndex),
                            accentDot: secondIndex == 1 ? c.accentBright : null,
                          ),
                        ),
                      ),
                      // Vertical curtain divider line
                      Positioned(
                        left: (dividerX - 1.25).clamp(0.0, width - 2.5),
                        top: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Container(
                            width: 2.5,
                            color: c.accent,
                          ),
                        ),
                      ),
                      // Handle knob with crisp < > chevrons
                      Positioned(
                        left: (dividerX - 20).clamp(0.0, width - 40),
                        top: 146,
                        child: IgnorePointer(
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: c.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.chevron_left_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        // 5 Quick-Snap Stops + Animated Sweep Control Bar (03_curtain_reveal.png)
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.hairline, width: 1.2),
                ),
                child: Row(
                  children: [
                    for (final stop in _stops)
                      Expanded(
                        child: TactilePressable(
                          key: ValueKey('curtain-stop-${stop.toInt()}'),
                          onTap: () {
                            if (_sweepController.isAnimating) {
                              _sweepController.stop();
                            }
                            widget.onSplitChanged(stop);
                          },
                          haptic: TactileHaptic.selection,
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: (widget.split - stop).abs() <= 6
                                  ? c.accentSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                              border: (widget.split - stop).abs() <= 6
                                  ? Border.all(color: c.accent, width: 1.2)
                                  : null,
                            ),
                            child: Text(
                              '${stop.toInt()}%',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: (widget.split - stop).abs() <= 6
                                    ? c.text
                                    : c.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            TactilePressable(
              key: const Key('transformation-curtain-sweep'),
              onTap: _toggleSweep,
              haptic: TactileHaptic.light,
              semanticLabel: sweeping ? 'Stop sweep' : 'Sweep reveal',
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: sweeping ? c.accent : c.accentSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.accent, width: 1.3),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      sweeping
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      size: 18,
                      color: sweeping ? Colors.white : c.accent,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      sweeping ? 'Stop' : 'Sweep',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: sweeping ? Colors.white : c.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DarkStatChip extends StatelessWidget {
  const _DarkStatChip({required this.label, this.highlight});

  final String label;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (highlight ?? Colors.white).withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: highlight ?? const Color(0xFFE6ECF0),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _CurtainTagPill extends StatelessWidget {
  const _CurtainTagPill({required this.text, this.accentDot});

  final String text;
  final Color? accentDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC0D1216),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: (accentDot ?? Colors.white).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accentDot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: accentDot,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlignReticleOverlay extends StatelessWidget {
  const _AlignReticleOverlay({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: const Key('transformation-align-reticle'),
      painter: _AlignReticlePainter(color),
    );
  }
}

class _AlignReticlePainter extends CustomPainter {
  const _AlignReticlePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Horizontal shoulder & waist alignment lines
    canvas.drawLine(
      Offset(0, size.height * 0.28),
      Offset(size.width, size.height * 0.28),
      guide,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.62),
      Offset(size.width, size.height * 0.62),
      guide,
    );
    // Center vertical plumb line
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      guide,
    );
    // Center alignment crosshair ring
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.28),
      7,
      guide..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _AlignReticlePainter old) => old.color != color;
}

class _SplitClipper extends CustomClipper<Rect> {
  const _SplitClipper(this.fraction);
  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(covariant _SplitClipper oldClipper) =>
      oldClipper.fraction != fraction;
}
