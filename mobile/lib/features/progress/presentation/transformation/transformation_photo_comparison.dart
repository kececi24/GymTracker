import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

class TransformationPhotoComparison extends StatelessWidget {
  const TransformationPhotoComparison({
    required this.photos,
    required this.pose,
    required this.latestFirst,
    required this.showSlider,
    required this.showCollage,
    required this.aligned,
    required this.split,
    required this.brightness,
    required this.onSplitChanged,
    required this.onEdit,
    this.imperial = false,
    super.key,
  });

  final List<TransformationPhoto> photos;
  final String pose;
  final bool latestFirst;
  final bool showSlider;
  final bool showCollage;
  final bool aligned;
  final double split;
  final double brightness;
  final ValueChanged<double> onSplitChanged;
  final ValueChanged<int> onEdit;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final firstIndex = latestFirst ? 1 : 0;
    final secondIndex = 1 - firstIndex;
    if (showSlider) return _sliderPair(context, firstIndex, secondIndex);

    final first = _photoCard(
      context,
      photos[firstIndex],
      firstIndex,
      height: 270,
    );
    final second = _photoCard(
      context,
      photos[secondIndex],
      secondIndex,
      height: 270,
    );
    if (showCollage) {
      return Column(children: [first, const SizedBox(height: 7), second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 7),
        Expanded(child: second),
      ],
    );
  }

  String _date(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year.toString().substring(2)}';
  }

  Widget _photoCard(
    BuildContext context,
    TransformationPhoto photo,
    int index, {
    required double height,
  }) {
    final c = context.gym;
    final imageBytes = photo.imageBytes;
    final hasImage = imageBytes != null;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            ColorFiltered(
              colorFilter: ColorFilter.matrix(<double>[
                brightness / 100,
                0,
                0,
                0,
                0,
                0,
                brightness / 100,
                0,
                0,
                0,
                0,
                0,
                brightness / 100,
                0,
                0,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: Transform.scale(
                scale: aligned ? 1.08 : 1,
                child: Image.memory(
                  imageBytes,
                  fit: BoxFit.cover,
                  alignment: aligned
                      ? const Alignment(0, -.2)
                      : Alignment.center,
                ),
              ),
            )
          else
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 45,
                    color: c.muted.withValues(alpha: .65),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add ${pose.toLowerCase()} photo',
                    textAlign: TextAlign.center,
                    style: GymTypography.body(fontSize: 10, color: c.muted),
                  ),
                ],
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x47000000),
                  Colors.transparent,
                  Color(0xE0000000),
                ],
                stops: [0, .4, 1],
              ),
            ),
          ),
          if (aligned)
            IgnorePointer(
              child: Column(
                children: List.generate(
                  3,
                  (_) => Expanded(
                    child: Row(
                      children: List.generate(
                        2,
                        (_) => Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: c.accent.withValues(alpha: .28),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 10,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xDB080810),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                index == 0 ? 'EARLIER' : 'LATER',
                style: GymTypography.display(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .64,
                  color: const Color(0xFFF0F0F8),
                ),
              ),
            ),
          ),
          Positioned(
            top: 9,
            right: 7,
            child: Semantics(
              button: true,
              container: true,
              excludeSemantics: true,
              label: 'Edit photo',
              child: InkWell(
                onTap: () => onEdit(index),
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xDB080810),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .09),
                    ),
                  ),
                  child: Icon(Icons.edit_outlined, size: 16, color: c.accent),
                ),
              ),
            ),
          ),
          Positioned(
            left: 11,
            right: 8,
            bottom: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (photo.isSaved)
                  Text(
                    _date(photo.date),
                    style: GymTypography.body(
                      fontSize: 8,
                      color: const Color(0xFFD4D4DF),
                    ),
                  ),
                const SizedBox(height: 2),
                if (photo.isSaved && photo.weight > 0)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatWeightNumber(
                            weightForDisplay(photo.weight, imperial: imperial),
                            decimals: imperial ? 1 : 2,
                          ),
                          style: GymTypography.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF0F0F8),
                          ),
                        ),
                        TextSpan(
                          text: ' ${weightUnit(imperial: imperial)}',
                          style: GymTypography.display(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF0F0F8),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 2),
                if (photo.isSaved && (photo.fat > 0 || photo.score > 0))
                  Text(
                    [
                      if (photo.fat > 0) 'BF ${formatPhotoNumber(photo.fat)}%',
                      if (photo.score > 0) 'Score ${photo.score}',
                    ].join(' · '),
                    style: GymTypography.body(
                      fontSize: 8,
                      color: const Color(0xFFD4D4DF),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderPair(BuildContext context, int firstIndex, int secondIndex) {
    final c = context.gym;
    return Column(
      children: [
        SizedBox(
          height: 320,
          child: LayoutBuilder(
            builder: (context, constraints) => ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _photoCard(
                      context,
                      photos[secondIndex],
                      secondIndex,
                      height: 320,
                    ),
                  ),
                  Positioned.fill(
                    child: ClipRect(
                      clipper: _SplitClipper(split / 100),
                      child: _photoCard(
                        context,
                        photos[firstIndex],
                        firstIndex,
                        height: 320,
                      ),
                    ),
                  ),
                  Positioned(
                    left: constraints.maxWidth * split / 100 - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: c.accent),
                  ),
                  Positioned(
                    left: constraints.maxWidth * split / 100 - 16,
                    top: 144,
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        '↔',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Reveal',
              style: GymTypography.body(fontSize: 10, color: c.muted),
            ),
            Expanded(
              child: Slider(
                value: split,
                min: 0,
                max: 100,
                activeColor: c.accent,
                onChanged: onSplitChanged,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SplitClipper extends CustomClipper<Rect> {
  const _SplitClipper(this.fraction);
  final double fraction;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  @override
  bool shouldReclip(covariant _SplitClipper oldClipper) =>
      oldClipper.fraction != fraction;
}
