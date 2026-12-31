import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gimo_mascot_view.dart';
import '../../../../shared/widgets/gymvia/gymvia_card.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

/// Pixel-faithful Delta Scorecard matching `01_side_by_side_front.png`:
///   - Top row: 46×46 circular live [GimoMascotView] + headline/subtitle + `XX DAYS` pill
///   - Bottom row: 3 equal-width tinted rounded stat tiles
///     (`BODY FAT` soft accent | `WEIGHT` neutral slate | `FAT LOST` warm gold).
class TransformationDeltaScorecard extends StatelessWidget {
  const TransformationDeltaScorecard({
    required this.pair,
    required this.imperial,
    required this.gimoFlexSignal,
    required this.showTips,
    required this.onTapGimo,
    required this.onToggleTips,
    super.key,
  });

  final List<TransformationPhoto> pair;
  final bool imperial;
  final int gimoFlexSignal;
  final bool showTips;
  final VoidCallback onTapGimo;
  final VoidCallback onToggleTips;

  @override
  Widget build(BuildContext context) {
    final c = context.gym;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final before = pair[0];
    final after = pair[1];
    final hasPair = before.isSaved && after.isSaved;
    final savedCount = pair.where((p) => p.isSaved).length;

    final days = after.date.difference(before.date).inDays.abs();
    final hasWeight = hasPair && before.weight > 0 && after.weight > 0;
    final hasFat = hasPair && before.fat > 0 && after.fat > 0;
    final hasScore = hasPair && before.score > 0 && after.score > 0;

    final weightDeltaDisplay = hasWeight
        ? weightForDisplay(after.weight - before.weight, imperial: imperial)
        : 0.0;
    final fatDelta = hasFat ? after.fat - before.fat : 0.0;
    final scoreDelta = hasScore ? after.score - before.score : 0;

    final hasEstFatMass = hasWeight && hasFat;
    final fatLostDisplay = hasEstFatMass
        ? weightForDisplay(
            (before.weight * before.fat - after.weight * after.fat) / 100.0,
            imperial: imperial,
          )
        : 0.0;

    final strongCut = hasFat && fatDelta <= -2.0;
    final improved =
        (hasFat && fatDelta < 0) || (hasScore && scoreDelta > 0);

    final gimoPose = !hasPair
        ? (savedCount == 0 ? GimoPose.wave : GimoPose.point)
        : strongCut
        ? GimoPose.trophy
        : improved
        ? GimoPose.flex
        : GimoPose.thumbsUp;

    final unit = weightUnit(imperial: imperial);

    final String headline;
    final String subtitle;
    if (!hasPair) {
      headline = savedCount == 0
          ? 'Start your transformation'
          : '1 of 2 check-ins ready';
      subtitle = 'Tap any photo to update dates & BF%';
    } else if (strongCut) {
      headline = 'Real definition showing!';
      subtitle = 'Tap any photo to update dates & BF%';
    } else if (improved) {
      headline = 'Visible progress locked in!';
      subtitle = 'Tap any photo to update dates & BF%';
    } else {
      headline = 'Comparison locked in!';
      subtitle = 'Tap any photo to update dates & BF%';
    }

    final bfValue = hasFat ? '${formatSignedPhotoNumber(fatDelta)}%' : '—';
    final weightValue = hasWeight
        ? '${formatSignedPhotoNumber(weightDeltaDisplay)} $unit'
        : '—';
    final fatLostLabel = hasEstFatMass && fatLostDisplay < 0
        ? 'FAT GAIN'
        : 'FAT LOST';
    final fatLostValue = hasEstFatMass
        ? '${formatPhotoNumber(fatLostDisplay.abs())} $unit'
        : '—';

    return GymViaCard(
      key: const Key('transformation-delta-scorecard'),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      radius: 22,
      backgroundColor: isDark ? c.card : Colors.white,
      borderColor: c.hairline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row: Mini Gimo + Headline/Subtitle + XX DAYS pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.accent, width: 1.5),
                ),
                child: ClipOval(
                  child: Center(
                    child: GimoMascotView(
                      pose: gimoPose,
                      size: 42,
                      flexSignal: gimoFlexSignal,
                      onTap: onTapGimo,
                      semanticLabel: 'Gimo transformation mascot',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TactilePressable(
                onTap: onToggleTips,
                haptic: TactileHaptic.selection,
                semanticLabel: 'Comparison notes',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    hasPair ? '$days DAYS' : 'TIPS',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                      color: isDark ? c.accentBright : c.accentDeep,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          // Bottom row: 3 equal tinted rounded stat boxes (BODY FAT | WEIGHT | FAT LOST)
          Row(
            children: [
              Expanded(
                child: _ScoreTile(
                  label: 'BODY FAT',
                  value: bfValue,
                  background: c.accentSoft,
                  border: c.accentHairline,
                  labelColor: isDark ? c.accentBright : c.accentDeep,
                  valueColor: isDark ? c.accentBright : c.accentDeep,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScoreTile(
                  label: 'WEIGHT',
                  value: weightValue,
                  background: isDark ? c.surface : const Color(0xFFF5F7F8),
                  border: c.hairline,
                  labelColor: c.muted,
                  valueColor: c.text,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScoreTile(
                  label: fatLostLabel,
                  value: fatLostValue,
                  background: isDark
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                      : const Color(0xFFFFF7E3),
                  border: isDark
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                      : const Color(0xFFFCE0A2),
                  labelColor: isDark
                      ? const Color(0xFFFCD34D)
                      : const Color(0xFFB46900),
                  valueColor: isDark
                      ? const Color(0xFFFCD34D)
                      : const Color(0xFFB46900),
                ),
              ),
            ],
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            sizeCurve: kGymViaEaseOut,
            crossFadeState: showTips
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'For the clearest comparison, match pose, camera height, and morning lighting. Measurements are user-entered.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.4,
                        color: c.muted,
                      ),
                    ),
                    if (hasScore) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Personal score delta: ${formatSignedPhotoNumber(scoreDelta)} pts',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: c.accent,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreTile extends StatelessWidget {
  const _ScoreTile({
    required this.label,
    required this.value,
    required this.background,
    required this.border,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color background;
  final Color border;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: border, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: labelColor,
              ),
            ),
          ),
          const SizedBox(height: 3),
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
        ],
      ),
    );
  }
}
