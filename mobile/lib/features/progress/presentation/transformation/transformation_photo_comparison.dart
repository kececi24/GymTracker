import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

/// Pixel-faithful Transformation Comparison Stage matching `01_side_by_side_front.png`,
/// `03_curtain_reveal.png`, and `05_empty_upload_state.png`:
///   - Side-by-Side (`310dp`): slate Before card + theme-glowing After card with
///     bottom frosted inset stat box + inline `Edit` pill, dashed theme-tinted
///     empty upload cards (`+` circle), and centered `38dp` white `<->` Swap circle.
///   - Curtain Reveal (`310dp`): direct drag-to-reveal curtain, single-line
///     BEFORE / AFTER top pills, 5 separate white stop pills (`15%..85%`),
///     and solid theme-accent `▶ Sweep` pill.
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
  static const _stops = <double>[15, 35, 50, 65, 85];

  late final AnimationController _sweepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final Animation<double> _sweepAnimation = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 50.0,
        end: 15.0,
      ).chain(CurveTween(curve: kGymViaEaseOut)),
      weight: 22,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 15.0,
        end: 85.0,
      ).chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 48,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 85.0,
        end: 50.0,
      ).chain(CurveTween(curve: kGymViaEaseOut)),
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
                height: 310,
                isAfterAccent: firstIndex == 1,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _photoCard(
                context,
                widget.photos[secondIndex],
                secondIndex,
                height: 310,
                isAfterAccent: secondIndex == 1,
              ),
            ),
          ],
        ),
        // Floating centered Swap (<->) circle matching 01_side_by_side_front.png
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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.accent, width: 1.6),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF11161A).withValues(alpha: 0.22),
                      blurRadius: 12,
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

  void _editPhoto(int index) {
    HapticFeedback.lightImpact();
    widget.onEdit(index);
  }

  Widget _editAction(int index, Widget child, {String? hint}) => Semantics(
    button: true,
    container: true,
    excludeSemantics: true,
    label: index == 0 ? 'Edit before photo' : 'Edit after photo',
    hint: hint,
    onTap: () => _editPhoto(index),
    child: child,
  );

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
    final showEmptyCard = !hasImage && !photo.isSaved;

    if (showEmptyCard) {
      return _buildEmptyUploadCard(
        context,
        index,
        height: height,
        interactive: interactive,
      );
    }

    final filter = widget.lighting.colorFilter;
    final unit = weightUnit(imperial: widget.imperial);

    final Gradient bgGradient = isAfterAccent
        ? RadialGradient(
            center: const Alignment(0, -0.15),
            radius: 0.92,
            colors: [
              Color.lerp(const Color(0xFF103025), c.accent, 0.36)!,
              Color.lerp(const Color(0xFF0C2019), c.accentDeep, 0.45)!,
              const Color(0xFF081410),
            ],
            stops: const [0.0, 0.56, 1.0],
          )
        : const RadialGradient(
            center: Alignment(0, -0.15),
            radius: 0.92,
            colors: [Color(0xFF283645), Color(0xFF19222C), Color(0xFF10151B)],
            stops: [0.0, 0.55, 1.0],
          );

    Widget media;
    if (hasImage) {
      media = Transform.scale(
        scale: widget.aligned ? 1.06 : 1.0,
        child: Image.memory(
          imageBytes,
          fit: BoxFit.cover,
          alignment: widget.aligned
              ? const Alignment(0, -0.15)
              : Alignment.center,
        ),
      );
      if (filter != null) {
        media = ColorFiltered(colorFilter: filter, child: media);
      }
    } else {
      media = DecoratedBox(
        decoration: BoxDecoration(gradient: bgGradient),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 42),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 30,
                  color: isAfterAccent
                      ? c.accentBright.withValues(alpha: 0.72)
                      : Colors.white.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add ${widget.pose.toLowerCase()} photo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: bgGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isAfterAccent
              ? c.accent
              : Colors.white.withValues(alpha: 0.12),
          width: isAfterAccent ? 1.8 : 1.2,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (interactive)
            GestureDetector(
              key: ValueKey('transformation-photo-slot-$index'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => _editPhoto(index),
              child: media,
            )
          else
            media,
          if (hasImage)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x52000000),
                      Colors.transparent,
                      Color(0xD8000000),
                    ],
                    stops: [0, 0.42, 1],
                  ),
                ),
              ),
            ),
          if (widget.aligned)
            IgnorePointer(child: _AlignReticleOverlay(color: c.accentBright)),
          // Top row: BEFORE (dark) / AFTER (solid accent) + Date pill
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isAfterAccent ? c.accent : const Color(0xCC0D1216),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      index == 0 ? 'BEFORE' : 'AFTER',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (photo.isSaved)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isAfterAccent
                              ? const Color(0x9E142822)
                              : const Color(0x99121820),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isAfterAccent
                                ? c.accentBright.withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatShortPhotoDate(photo.date),
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEAFBF1),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Bottom Frosted Inset Stat Footer + inline Edit pill (01_side_by_side_front.png)
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              decoration: BoxDecoration(
                color: isAfterAccent
                    ? const Color(0xD4091210)
                    : const Color(0xD410161C),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: isAfterAccent
                      ? c.accent.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.12),
                  width: 1.2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: photo.weight > 0
                              ? Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: formatWeightNumber(
                                          weightForDisplay(
                                            photo.weight,
                                            imperial: widget.imperial,
                                          ),
                                          decimals: 1,
                                        ),
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' $unit',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isAfterAccent
                                              ? c.accentBright
                                              : const Color(0xFFB4C0CA),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const Text(
                                  'Log stats',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                      if (interactive) ...[
                        const SizedBox(width: 4),
                        _editAction(
                          index,
                          InkWell(
                            onTap: () => _editPhoto(index),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isAfterAccent
                                    ? c.accent
                                    : Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Edit',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: 'Body Fat  ',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB4C6C0),
                            ),
                          ),
                          TextSpan(
                            text: photo.fat > 0
                                ? '${formatPhotoNumber(photo.fat)}%'
                                : '—',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isAfterAccent
                                  ? c.accentBright
                                  : Colors.white,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Dashed theme-tinted empty upload card matching `05_empty_upload_state.png`.
  Widget _buildEmptyUploadCard(
    BuildContext context,
    int index, {
    required double height,
    required bool interactive,
  }) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final content = SizedBox(
      height: height,
      child: CustomPaint(
        painter: _DashedRRectPainter(
          color: c.accent,
          radius: 22,
          strokeWidth: 1.6,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Stack(
            children: [
              if (interactive)
                Positioned.fill(
                  child: GestureDetector(
                    key: ValueKey('transformation-photo-slot-$index'),
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: () => _editPhoto(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: 142,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: isDark ? c.card : Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.accent,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 28,
                                    color: c.accent,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Add ${widget.pose.toLowerCase()} photo',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tap to upload instantly',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? c.accentBright
                                        : c.accentDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return interactive
        ? _editAction(index, content, hint: 'Add a photo or log your check-in')
        : content;
  }

  Widget _buildCurtainReveal(
    BuildContext context,
    int firstIndex,
    int secondIndex,
  ) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
          height: 310,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final dividerX = (width * widget.split / 100).clamp(0.0, width);
              return GestureDetector(
                key: const Key('transformation-curtain-stage'),
                excludeFromSemantics: true,
                onHorizontalDragStart: (d) =>
                    _scrubFromLocalDx(d.localPosition.dx, width),
                onHorizontalDragUpdate: (d) =>
                    _scrubFromLocalDx(d.localPosition.dx, width),
                onTapUp: (d) => _scrubFromLocalDx(d.localPosition.dx, width),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _photoCard(
                          context,
                          rightPhoto,
                          secondIndex,
                          height: 310,
                          isAfterAccent: secondIndex == 1,
                          interactive: false,
                        ),
                      ),
                      Positioned.fill(
                        child: ClipRect(
                          clipper: _SplitClipper(widget.split / 100),
                          child: _photoCard(
                            context,
                            leftPhoto,
                            firstIndex,
                            height: 310,
                            isAfterAccent: firstIndex == 1,
                            interactive: false,
                          ),
                        ),
                      ),
                      for (final entry in [
                        (left: true, photo: leftPhoto, index: firstIndex),
                        (left: false, photo: rightPhoto, index: secondIndex),
                      ])
                        Positioned(
                          top: 0,
                          left: entry.left ? 8 : null,
                          right: entry.left ? null : 8,
                          child: _editAction(
                            entry.index,
                            InkWell(
                              onTap: () => _editPhoto(entry.index),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: 48,
                                  maxWidth: width * 0.45,
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _CurtainTagPill(
                                      text: badgeText(entry.photo, entry.index),
                                      solidColor: entry.index == 1
                                          ? c.accent
                                          : const Color(0xCC0D1216),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Vertical divider line
                      Positioned(
                        left: (dividerX - 1.25).clamp(0.0, width - 2.5),
                        top: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Container(width: 2.5, color: c.accent),
                        ),
                      ),
                      // Handle knob with crisp < > chevrons
                      Positioned(
                        left: (dividerX - 20).clamp(0.0, width - 40),
                        top: 135,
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
        // 5 Separate White Stop Pills (15%..85%) + Solid Green Sweep Pill (03_curtain_reveal.png)
        Row(
          children: [
            for (final stop in _stops) ...[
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
                          : (isDark ? c.card : Colors.white),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (widget.split - stop).abs() <= 6
                            ? c.accent
                            : c.hairline,
                        width: (widget.split - stop).abs() <= 6 ? 1.4 : 1.1,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${stop.toInt()}%',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: (widget.split - stop).abs() <= 6
                              ? c.text
                              : c.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 5),
            ],
            TactilePressable(
              key: const Key('transformation-curtain-sweep'),
              onTap: _toggleSweep,
              haptic: TactileHaptic.light,
              semanticLabel: sweeping ? 'Stop sweep' : 'Sweep reveal',
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      sweeping ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      sweeping ? 'Stop' : 'Sweep',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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

class _CurtainTagPill extends StatelessWidget {
  const _CurtainTagPill({required this.text, required this.solidColor});

  final String text;
  final Color solidColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: solidColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.edit_outlined, size: 12, color: Colors.white),
          const SizedBox(width: 4),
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

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );

    const dashWidth = 7.0;
    const dashSpace = 5.0;
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth;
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
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(0, size.height * 0.28),
      Offset(size.width, size.height * 0.28),
      guide,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.54),
      Offset(size.width, size.height * 0.54),
      guide,
    );
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      guide,
    );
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
