import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../shared/rive/gimo_mascot_view.dart';
import '../../../../shared/widgets/gymvia/gymvia_ui.dart';
import '../../domain/progress_models.dart';
import '../progress_formatters.dart';

/// Compare actual boundary weeks, never the first/last *non-null* value.
/// Replacing a missing endpoint with an interior one mislabels that week.
double? _change(List<double?> values) {
  if (values.length < 2) return null;
  final first = values.first;
  final last = values.last;
  return first == null || last == null ? null : last - first;
}

String _signed(double value) =>
    '${value > 0 ? '+' : ''}${formatCompactAxisValue(value)}';

TextStyle _figure(BuildContext context, {double size = 22}) => TextStyle(
  color: context.gym.text,
  fontSize: size,
  fontWeight: FontWeight.w800,
  fontFeatures: const [FontFeature.tabularFigures()],
);

class ProgressVolumeHero extends StatelessWidget {
  const ProgressVolumeHero({
    required this.weeks,
    required this.values,
    required this.unit,
    required this.onTap,
    this.message,
    super.key,
  });

  final int weeks;
  final List<double?> values;
  final String unit;
  final VoidCallback onTap;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final first = values.firstOrNull;
    final last = values.lastOrNull;
    final completeWindow = values.length == weeks;
    final change = completeWindow ? _change(values) : null;
    final percent = first != null && first > 0 && change != null
        ? change / first * 100
        : null;
    final maxValue = math.max(first ?? 0.0, last ?? 0.0);
    final headline =
        message ??
        (change == null
            ? 'Resistance volume'
            : change == 0
            ? 'Weekly volume unchanged'
            : '${_signed(change)} $unit vs week 1');
    final mascot = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FlexMascot(),
        Text('Tap Gimo', style: TextStyle(color: colors.muted, fontSize: 11)),
      ],
    );
    final stats = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            GymViaDeltaBadge(
              label: '$weeks-WEEK VOLUME',
              tone: GymViaBadgeTone.neutral,
            ),
            if (message == null && percent != null && percent.isFinite)
              GymViaDeltaBadge(
                key: const Key('progress-volume-delta'),
                label: '${_signed(percent.roundToDouble())}%',
                tone: GymViaBadgeTone.solidAccent,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(headline, style: _figure(context, size: 18)),
        if (message == null) ...[
          const SizedBox(height: 6),
          for (final entry in [
            (completeWindow ? 'W1' : 'First', first),
            (completeWindow ? 'NOW' : 'Last', last),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(entry.$1, style: _figure(context, size: 11)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ExcludeSemantics(
                      child: TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 200),
                        curve: kGymViaEaseOut,
                        tween: Tween(
                          end: entry.$2 == null || maxValue == 0
                              ? 0
                              : (entry.$2! / maxValue).clamp(0, 1).toDouble(),
                        ),
                        builder: (_, fraction, _) => LinearProgressIndicator(
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(5),
                          value: fraction,
                          color: entry.$1 == 'NOW' || entry.$1 == 'Last'
                              ? colors.accent
                              : colors.muted,
                          backgroundColor: colors.fill,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      entry.$2 == null
                          ? '—'
                          : formatCompactAxisValue(entry.$2!),
                      style: _figure(context, size: 12),
                    ),
                  ),
                ],
              ),
            ),
        ],
        Text(
          'Open volume chart',
          style: TextStyle(fontSize: 11, color: colors.muted),
        ),
      ],
    );
    return GymViaCard(
      highlighted: true,
      onTap: onTap,
      semanticLabel: 'Open resistance volume details, $unit',
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (MediaQuery.textScalerOf(context).scale(1) >= 1.5 ||
              constraints.maxWidth < 280) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [mascot, const SizedBox(height: 8), stats],
            );
          }
          return Row(
            children: [
              mascot,
              const SizedBox(width: 12),
              Expanded(child: stats),
            ],
          );
        },
      ),
    );
  }
}

/// The wrapper fires the authored flex trigger; a brief press response still
/// acknowledges the tap when the Rive runtime is unavailable.
class _FlexMascot extends StatefulWidget {
  const _FlexMascot();

  @override
  State<_FlexMascot> createState() => _FlexMascotState();
}

class _FlexMascotState extends State<_FlexMascot>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.1), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.1, end: 1.0), weight: 60),
  ]).animate(_motion);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _scale,
    child: GimoMascotView(
      pose: GimoPose.flex,
      size: 72,
      onTap: () {
        if (!MediaQuery.disableAnimationsOf(context)) _motion.forward(from: 0);
      },
      semanticLabel: 'Tap Gimo to flex',
    ),
  );
}

class StudioSessionsCard extends StatelessWidget {
  const StudioSessionsCard({
    required this.values,
    required this.onTap,
    this.message,
    super.key,
  });

  final List<int?> values;
  final VoidCallback onTap;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final latest = values.lastOrNull;
    final previous = values.length >= 2 ? values[values.length - 2] : null;
    final recent = values.skip(math.max(0, values.length - 5)).toList();
    final maxValue = recent.whereType<int>().fold(0, math.max);
    final activeWeeks = values.reversed
        .takeWhile((n) => n != null && n > 0)
        .length;
    return GymViaCard(
      onTap: onTap,
      semanticLabel: 'Open sessions per week details',
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SESSIONS', style: _figure(context, size: 12)),
          const SizedBox(height: 6),
          if (message != null)
            Text(message!)
          else ...[
            Text(
              latest == null ? '— /week' : '$latest /week',
              style: _figure(context),
            ),
            if (previous != null && latest != null)
              GymViaDeltaBadge(
                label: '${_signed((latest - previous).toDouble())}/wk',
              ),
            const SizedBox(height: 14),
            if (recent.isNotEmpty)
              Semantics(
                image: true,
                label:
                    'Recent weekly sessions: ${recent.map((n) => n?.toString() ?? "not reported").join(", ")}',
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final n in recent)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Container(
                            height: n == null || maxValue == 0
                                ? 3
                                : 3 + 50 * n / maxValue,
                            decoration: BoxDecoration(
                              color: n == null || n == 0
                                  ? colors.hairline
                                  : colors.accent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (activeWeeks > 0) ...[
              const SizedBox(height: 8),
              Text(
                '$activeWeeks active ${activeWeeks == 1 ? "week" : "weeks"} in a row',
                style: TextStyle(color: colors.muted, fontSize: 11),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class StudioRepCard extends StatelessWidget {
  const StudioRepCard({
    required this.values,
    required this.weighted,
    required this.onChanged,
    required this.onTap,
    this.message,
    super.key,
  });
  final List<int?> values;
  final bool weighted;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTap;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final current = values.lastOrNull;
    final change = _change([for (final n in values) n?.toDouble()]);
    return GymViaCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('REP POWER', style: _figure(context, size: 12)),
          const SizedBox(height: 3),
          GymViaSegmentedPill<bool>(
            expand: true,
            height: 58,
            horizontalPadding: 1,
            options: const [
              GymViaPillOption(
                value: true,
                label: 'W',
                semanticLabel: 'Weighted repetitions',
                key: Key('progress-rep-power-weighted'),
              ),
              GymViaPillOption(
                value: false,
                label: 'BW',
                semanticLabel: 'Bodyweight repetitions',
                key: Key('progress-rep-power-bodyweight'),
              ),
            ],
            selected: weighted,
            onSelected: onChanged,
          ),
          TactilePressable(
            key: const Key('progress-bodyweight-card'),
            onTap: onTap,
            semanticLabel: 'Open repetitions chart',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message != null)
                      Text(message!)
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            current == null ? '— reps' : '$current reps',
                            style: _figure(context, size: 18),
                          ),
                          if (change != null)
                            GymViaDeltaBadge(label: _signed(change)),
                        ],
                      ),
                    Text(
                      weighted
                          ? 'Weighted repetitions'
                          : 'Bodyweight repetitions',
                      style: TextStyle(color: colors.muted, fontSize: 11),
                    ),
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

class ConsistencyMilestone extends StatelessWidget {
  const ConsistencyMilestone({
    required this.data,
    required this.weeks,
    super.key,
  });
  final ProgressData data;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    // This API badge's currentValue is the full number of completed workouts,
    // even after it has been earned. History can be a truncated list.
    final accountCount = data.badges
        .where((b) => b.id == 'first-workout')
        .firstOrNull
        ?.currentValue;
    final weekly = data.weeks.map((w) => w.sessions).toList();
    final count =
        accountCount ??
        (weekly.length == weeks && !weekly.contains(null)
            ? weekly.whereType<int>().fold<int>(0, (sum, n) => sum + n)
            : null);
    const milestones = [1, 5, 10, 25, 50, 100];
    final target = count == null
        ? null
        : milestones.where((n) => n > count).firstOrNull ??
              (count ~/ 25 + 1) * 25;
    final scope = accountCount == null ? 'in $weeks weeks' : 'all time';
    return GymViaCard(
      key: const Key('progress-consistency-milestone'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.star_rounded, color: context.gym.amber),
              Text('Consistency milestone', style: _figure(context, size: 14)),
              if (count != null && target != null)
                GymViaDeltaBadge(
                  label: '${target - count} left',
                  tone: GymViaBadgeTone.gold,
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (count == null || target == null)
            const Text('Workout count unavailable for this period.')
          else ...[
            Text('$count / $target workouts · $scope'),
            const SizedBox(height: 5),
            LinearProgressIndicator(
              value: (count / target).clamp(0, 1).toDouble(),
              color: context.gym.accent,
              backgroundColor: context.gym.fill,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ],
      ),
    );
  }
}
