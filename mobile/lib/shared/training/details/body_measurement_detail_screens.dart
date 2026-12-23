import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/dashboard_components.dart';
import '../../../core/widgets/detail_scaffold.dart';
import '../../../features/onboarding/data/onboarding_options.dart';
import '../../../features/profile/domain/weight_formatters.dart';

double? _computeBmi(num? heightCm, num? weightKg) {
  if (heightCm == null || weightKg == null) return null;
  final meters = heightCm.toDouble() / 100.0;
  final kg = weightKg.toDouble();
  if (meters <= 0 || kg <= 0) return null;
  return kg / (meters * meters);
}

String _bmiCategory(double bmi) {
  if (bmi < 18.5) return 'Underweight';
  if (bmi < 25.0) return 'Normal';
  if (bmi < 30.0) return 'Overweight';
  return 'Obese';
}

/// Enlarged Height measurement detail screen opened from `MuscleMapScreen`.
class HeightDetailScreen extends StatelessWidget {
  const HeightDetailScreen({
    required this.heightCm,
    required this.imperial,
    this.weightKg,
    this.profileName,
    super.key,
  });

  final num? heightCm;
  final num? weightKg;
  final bool imperial;
  final String? profileName;

  @override
  Widget build(BuildContext context) {
    final hasHeight = heightCm != null && heightCm! > 0;
    final bmi = _computeBmi(heightCm, weightKg);
    final minCm = hasHeight
        ? math.min(140.0, heightCm!.toDouble() - 10)
        : 140.0;
    final maxCm = hasHeight
        ? math.max(210.0, heightCm!.toDouble() + 10)
        : 210.0;
    final normalized = hasHeight
        ? ((heightCm!.toDouble() - minCm) / math.max(1.0, maxCm - minCm)).clamp(
            0.0,
            1.0,
          )
        : null;
    final scaleLabels = imperial
        ? const ["4'7\"", "5'3\"", "5'11\"", "6'7\"", "6'11\""]
        : const ['140', '158', '175', '193', '210 cm'];

    return _BodyMeasurementDetailView(
      screenKey: const Key('height-detail-screen'),
      backKey: const Key('height-detail-back'),
      valueKey: const Key('height-detail-value'),
      title: 'Height',
      icon: Icons.height_rounded,
      badgeLabel: imperial ? 'IMPERIAL' : 'METRIC',
      profileName: profileName,
      displayValue: displayHeight(heightCm, imperial: imperial),
      hasValue: hasHeight,
      emptyHint: 'Add your height in Profile to see your scale marker.',
      normalized: normalized,
      scaleLabels: scaleLabels,
      metricValue: hasHeight ? displayHeight(heightCm, imperial: false) : '—',
      imperialValue: hasHeight ? displayHeight(heightCm, imperial: true) : '—',
      bmiValue: bmi == null ? '—' : bmi.toStringAsFixed(1),
    );
  }
}

/// Enlarged Weight measurement detail screen opened from `MuscleMapScreen`.
class WeightDetailScreen extends StatelessWidget {
  const WeightDetailScreen({
    required this.weightKg,
    required this.imperial,
    this.heightCm,
    this.profileName,
    super.key,
  });

  final num? weightKg;
  final num? heightCm;
  final bool imperial;
  final String? profileName;

  @override
  Widget build(BuildContext context) {
    final hasWeight = weightKg != null && weightKg! > 0;
    final bmi = _computeBmi(heightCm, weightKg);
    final minKg = hasWeight ? math.min(40.0, weightKg!.toDouble() - 10) : 40.0;
    final maxKg = hasWeight
        ? math.max(140.0, weightKg!.toDouble() + 10)
        : 140.0;
    final normalized = hasWeight
        ? ((weightKg!.toDouble() - minKg) / math.max(1.0, maxKg - minKg)).clamp(
            0.0,
            1.0,
          )
        : null;
    final scaleLabels = [
      for (var i = 0; i < 4; i++)
        '${weightForDisplay(minKg + (maxKg - minKg) * i / 4, imperial: imperial).round()}',
      '${weightForDisplay(maxKg, imperial: imperial).round()} ${weightUnit(imperial: imperial)}',
    ];

    return _BodyMeasurementDetailView(
      screenKey: const Key('weight-detail-screen'),
      backKey: const Key('weight-detail-back'),
      valueKey: const Key('weight-detail-value'),
      title: 'Weight',
      icon: Icons.monitor_weight_outlined,
      badgeLabel: bmi != null
          ? _bmiCategory(bmi).toUpperCase()
          : (imperial ? 'IMPERIAL' : 'METRIC'),
      profileName: profileName,
      displayValue: displayWeight(weightKg, imperial: imperial),
      hasValue: hasWeight,
      emptyHint: 'Add your weight in Profile to see your scale marker.',
      normalized: normalized,
      scaleLabels: scaleLabels,
      bmiValue: bmi == null ? '—' : bmi.toStringAsFixed(1),
    );
  }
}

class _BodyMeasurementDetailView extends StatelessWidget {
  const _BodyMeasurementDetailView({
    required this.screenKey,
    required this.backKey,
    required this.valueKey,
    required this.title,
    required this.icon,
    required this.badgeLabel,
    required this.profileName,
    required this.displayValue,
    required this.hasValue,
    required this.emptyHint,
    required this.normalized,
    required this.scaleLabels,
    this.metricValue,
    this.imperialValue,
    required this.bmiValue,
  });

  final Key screenKey;
  final Key backKey;
  final Key valueKey;
  final String title;
  final IconData icon;
  final String badgeLabel;
  final String? profileName;
  final String displayValue;
  final bool hasValue;
  final String emptyHint;
  final double? normalized;
  final List<String> scaleLabels;
  final String? metricValue;
  final String? imperialValue;
  final String bmiValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return HomeWidgetDetailSheetScaffold(
      screenKey: screenKey,
      backKey: backKey,
      scrollKey: ValueKey('body-measurement-${title.toLowerCase()}-scroll'),
      headerLabel: title,
      child: DashboardCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: colors.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: GymTypography.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badgeLabel,
                    style: GymTypography.display(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              profileName?.trim().isNotEmpty == true
                  ? '${profileName!.trim()} · Body measurement'
                  : 'Body measurement',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GymTypography.body(fontSize: 12, color: colors.muted),
            ),
            const SizedBox(height: 22),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  displayValue,
                  key: valueKey,
                  style: GymTypography.display(
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                    height: 1.05,
                  ),
                ),
              ),
            ),
            if (!hasValue) ...[
              const SizedBox(height: 6),
              Center(
                child: Text(
                  emptyHint,
                  textAlign: TextAlign.center,
                  style: GymTypography.body(fontSize: 12, color: colors.muted),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 76,
              width: double.infinity,
              child: CustomPaint(
                painter: _MeasurementScalePainter(
                  normalizedValue: normalized,
                  accentColor: colors.accent,
                  tickColor: colors.muted.withValues(alpha: 0.4),
                  trackColor: colors.fill,
                  borderColor: colors.hairline,
                  cardColor: colors.card,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < scaleLabels.length; i++)
                  Expanded(
                    child: Text(
                      scaleLabels[i],
                      textAlign: i == 0
                          ? TextAlign.left
                          : i == scaleLabels.length - 1
                          ? TextAlign.right
                          : TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.body(
                        fontSize: 10,
                        color: colors.muted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: colors.hairline),
            const SizedBox(height: 14),
            Row(
              children: [
                if (metricValue case final value?)
                  Expanded(
                    child: DetailStatCell(label: 'METRIC', value: value),
                  ),
                if (imperialValue case final value?)
                  Expanded(
                    child: DetailStatCell(label: 'IMPERIAL', value: value),
                  ),
                Expanded(
                  child: DetailStatCell(label: 'BMI', value: bmiValue),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MeasurementScalePainter extends CustomPainter {
  const _MeasurementScalePainter({
    required this.normalizedValue,
    required this.accentColor,
    required this.tickColor,
    required this.trackColor,
    required this.borderColor,
    required this.cardColor,
  });

  final double? normalizedValue;
  final Color accentColor;
  final Color tickColor;
  final Color trackColor;
  final Color borderColor;
  final Color cardColor;

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 8.0;
    final left = padX;
    final right = math.max(left + 1, size.width - padX);
    final usableW = right - left;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 12, size.width, size.height - 20),
      const Radius.circular(12),
    );

    canvas.drawRRect(trackRect, Paint()..color = trackColor);
    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    const totalTicks = 28;
    final bottomY = size.height - 14;
    for (var i = 0; i <= totalTicks; i++) {
      final frac = i / totalTicks;
      final x = left + usableW * frac;
      final isMajor = i % 7 == 0;
      final isMedium = !isMajor && i % 2 == 0;
      final tickH = isMajor ? 24.0 : (isMedium ? 16.0 : 10.0);
      final paint = Paint()
        ..color = isMajor ? tickColor.withValues(alpha: 0.85) : tickColor
        ..strokeWidth = isMajor ? 1.8 : 1.1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, bottomY), Offset(x, bottomY - tickH), paint);
    }

    final norm = normalizedValue;
    if (norm == null) return;

    final markerX = left + usableW * norm.clamp(0.0, 1.0);
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 12, math.max(12.0, markerX), size.height - 20),
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(trackRect);
    canvas.drawRRect(
      fillRect,
      Paint()
        ..shader =
            LinearGradient(
              colors: [
                accentColor.withValues(alpha: 0.04),
                accentColor.withValues(alpha: 0.22),
              ],
            ).createShader(
              Rect.fromLTWH(0, 12, math.max(12.0, markerX), size.height),
            ),
    );
    canvas.restore();

    canvas.drawLine(
      Offset(markerX, 8),
      Offset(markerX, bottomY + 2),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(markerX, 12),
      8,
      Paint()..color = accentColor.withValues(alpha: 0.22),
    );
    canvas.drawCircle(Offset(markerX, 12), 4.8, Paint()..color = accentColor);
    canvas.drawCircle(Offset(markerX, 12), 2.1, Paint()..color = cardColor);
  }

  @override
  bool shouldRepaint(covariant _MeasurementScalePainter old) =>
      old.normalizedValue != normalizedValue ||
      old.accentColor != accentColor ||
      old.tickColor != tickColor ||
      old.trackColor != trackColor;
}
