import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gimo_mascot_view.dart';
import '../../../../shared/widgets/gymvia/gymvia_card.dart';
import '../../../../shared/widgets/gymvia/gymvia_delta_badge.dart';
import '../../../../shared/widgets/gymvia/tactile_pressable.dart';
import '../../../profile/domain/weight_formatters.dart';
import '../../domain/transformation_photo.dart';
import 'transformation_photo_formatter.dart';

/// Reactive Transformation Delta Scorecard pairing a live mini [GimoMascotView]
/// with feel-good tabular-figure delta badges (`Days`, `Weight Δ`, `BF % Δ`,
/// `Est. Fat Δ`, `Score Δ`) and collapsible honest comparison tips.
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
    final before = pair[0];
    final after = pair[1];
    final hasPair = before.isSaved && after.isSaved;
    final savedCount = pair.where((p) => p.isSaved).length;

    final days = after.date.difference(before.date).inDays.abs();
    final hasWeight = before.weight > 0 && after.weight > 0;
    final hasFat = before.fat > 0 && after.fat > 0;
    final hasScore = before.score > 0 && after.score > 0;

    final weightDeltaDisplay = hasWeight
        ? weightForDisplay(after.weight - before.weight, imperial: imperial)
        : 0.0;
    final fatDelta = hasFat ? after.fat - before.fat : 0.0;
    final scoreDelta = hasScore ? after.score - before.score : 0;

    // Estimated fat mass delta (kg -> display unit) when both weight & BF% exist.
    final hasEstFatMass = hasPair && hasWeight && hasFat;
    final fatMassBeforeKg = before.weight * (before.fat / 100.0);
    final fatMassAfterKg = after.weight * (after.fat / 100.0);
    final estFatDeltaDisplay = hasEstFatMass
        ? weightForDisplay(fatMassAfterKg - fatMassBeforeKg, imperial: imperial)
        : 0.0;

    final strongCut = hasPair && hasFat && fatDelta <= -2.0;
    final improved =
        hasPair &&
        ((hasFat && fatDelta < 0) || (hasScore && scoreDelta > 0));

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
      subtitle = savedCount == 0
          ? 'Tap either photo frame to add your first Before & After check-in.'
          : 'Add your second check-in to unlock live delta stats.';
    } else if (strongCut) {
      headline = 'Serious leaning progress!';
      subtitle = '$days days of visible definition & discipline.';
    } else if (improved) {
      headline = 'Real progress in $days days';
      subtitle = 'Keep snapping in matching light & pose.';
    } else {
      headline = '$days-day comparison locked in';
      subtitle = 'Log weight, body fat %, or score to track exact deltas.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GymViaCard(
          key: const Key('transformation-delta-scorecard'),
          highlighted: hasPair,
          padding: const EdgeInsets.all(14),
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.accentHairline, width: 1.4),
                    ),
                    child: ClipOval(
                      child: Center(
                        child: GimoMascotView(
                          pose: gimoPose,
                          size: 56,
                          flexSignal: gimoFlexSignal,
                          onTap: onTapGimo,
                          semanticLabel: 'Gimo transformation mascot',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headline,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TactilePressable(
                    onTap: onToggleTips,
                    haptic: TactileHaptic.selection,
                    semanticLabel: 'Comparison notes',
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: showTips ? c.accentSoft : c.fill,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: showTips ? c.accent : c.hairline,
                          ),
                        ),
                        child: Icon(
                          showTips
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.info_outline_rounded,
                          size: 17,
                          color: showTips ? c.accent : c.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (hasPair) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    GymViaDeltaBadge(
                      icon: Icons.calendar_today_rounded,
                      label: '$days days',
                      tone: GymViaBadgeTone.neutral,
                    ),
                    if (hasWeight)
                      GymViaDeltaBadge(
                        icon: Icons.monitor_weight_outlined,
                        label: '${formatSignedPhotoNumber(weightDeltaDisplay)} $unit',
                        tone: GymViaBadgeTone.softAccent,
                      ),
                    if (hasFat)
                      GymViaDeltaBadge(
                        icon: Icons.local_fire_department_rounded,
                        label: '${formatSignedPhotoNumber(fatDelta)}% BF',
                        tone: fatDelta < 0
                            ? GymViaBadgeTone.solidAccent
                            : GymViaBadgeTone.softAccent,
                      ),
                    if (hasEstFatMass)
                      GymViaDeltaBadge(
                        icon: Icons.bolt_rounded,
                        label:
                            '${formatSignedPhotoNumber(estFatDeltaDisplay)} $unit fat',
                        tone: estFatDeltaDisplay < 0
                            ? GymViaBadgeTone.softAccent
                            : GymViaBadgeTone.neutral,
                      ),
                    if (hasScore)
                      GymViaDeltaBadge(
                        icon: Icons.star_rounded,
                        label: 'Score ${formatSignedPhotoNumber(scoreDelta)}',
                        tone: scoreDelta > 0
                            ? GymViaBadgeTone.gold
                            : GymViaBadgeTone.neutral,
                      ),
                  ],
                ),
              ],
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 200),
                sizeCurve: kGymViaEaseOut,
                crossFadeState: showTips
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CONSISTENT CHECK-IN TIPS',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Use the same pose, distance, camera height, and morning lighting for the fairest comparison.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            height: 1.4,
                            color: c.muted,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Measurements and scores are self-entered, not automated body-scan estimates.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
