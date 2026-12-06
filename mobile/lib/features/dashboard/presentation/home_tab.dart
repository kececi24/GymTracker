import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/gym_hero_backdrop.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../history/progress_repository.dart';
import '../data/home_demo_data.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/dashboard_components.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.completedWorkoutIndexes,
    required this.onToggleWorkout,
    required this.onOpenMuscleMap,
    required this.displayName,
    required this.motivation,
    required this.bodyMap,
    required this.bodyMapUnavailable,
    required this.streak,
    this.now,
    super.key,
  });

  final Set<int> completedWorkoutIndexes;
  final ValueChanged<int> onToggleWorkout;
  final VoidCallback onOpenMuscleMap;
  final String displayName;
  final String motivation;
  final BodyMapData? bodyMap;
  final bool bodyMapUnavailable;
  final int? streak;
  final DateTime? now;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    key: const Key('home-screen'),
    slivers: [
      SliverToBoxAdapter(
        child: _HomeHero(
          displayName: displayName,
          motivation: motivation,
          bodyMap: bodyMap,
          bodyMapUnavailable: bodyMapUnavailable,
          streak: streak,
          now: now,
          onOpenMuscleMap: onOpenMuscleMap,
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
        sliver: SliverList.list(
          children: [
            _ProgressOverview(),
            const SizedBox(height: 12),
            _MuscleFocusCard(
              onTap: onOpenMuscleMap,
              data: bodyMap,
              unavailable: bodyMapUnavailable,
            ),
            const SizedBox(height: 16),
            DashboardSectionLabel(
              label: 'Sample lifts',
              trailing: Text(
                'SAMPLE PREVIEW · ${completedWorkoutIndexes.length}/${homeWorkouts.length}',
                key: const Key('workout-completion-count'),
                style: GymTypography.body(fontSize: 9, color: context.gym.accent),
              ),
            ),
            const SizedBox(height: 10),
            ...List.generate(
              homeWorkouts.length,
              (index) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WorkoutTile(
                  key: Key('home-workout-$index'),
                  workout: homeWorkouts[index],
                  completed: completedWorkoutIndexes.contains(index),
                  onTap: () => onToggleWorkout(index),
                ),
              ),
            ),
            const SizedBox(height: 4),
            DashboardCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const DashboardSectionLabel(
                    label: 'This Week · Sample preview',
                  ),
                  const SizedBox(height: 12),
                  WeekActivityChart(activity: homeWeekActivity),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const _StreakCard(),
          ],
        ),
      ),
    ],
  );
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.displayName,
    required this.motivation,
    required this.bodyMap,
    required this.bodyMapUnavailable,
    required this.streak,
    required this.onOpenMuscleMap,
    this.now,
  });

  final String displayName;
  final String motivation;
  final BodyMapData? bodyMap;
  final bool bodyMapUnavailable;
  final int? streak;
  final DateTime? now;
  final VoidCallback onOpenMuscleMap;

  String get _dateLabel {
    final today = (now ?? DateTime.now()).toLocal();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${weekdays[today.weekday - 1]} ${months[today.month - 1]} ${today.day}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final neutralColor = BodyMapVisual.neutralFor(Theme.of(context).brightness);
    final compact = MediaQuery.sizeOf(context).width <= 340;
    final trimmedName = displayName.trim();
    final firstName = trimmedName.isEmpty
        ? 'Athlete'
        : trimmedName.split(RegExp(r'\s+')).first;
    final mapWidth = compact ? 170.0 : 200.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 400),
      child: Stack(
        children: [
          const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GYMTRACKER',
                              style: GymTypography.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: colors.accent,
                                letterSpacing: 2.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${streak == null ? 'TODAY' : 'DAY $streak'} · $_dateLabel',
                              style: GymTypography.body(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: colors.text.withValues(alpha: .72),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.bolt_rounded, color: colors.accent, size: 20),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              'HEY, ',
                              maxLines: 1,
                              style: GymTypography.display(
                                fontSize: compact ? 30 : 36,
                                fontWeight: FontWeight.w700,
                                color: colors.text,
                                height: 1.05,
                              ),
                            ),
                            Text(
                              firstName.toUpperCase(),
                              maxLines: 1,
                              style: GymTypography.display(
                                fontSize: compact ? 30 : 36,
                                fontWeight: FontWeight.w700,
                                color: colors.accent,
                                height: 1.05,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // const SizedBox(height: 12),
                      // Text(
                      //   motivation,
                      //   style: GymTypography.body(
                      //     fontSize: compact ? 10 : 11,
                      //     color: colors.muted,
                      //     height: 1.4,
                      //   ),
                      // ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: InkWell(
                      key: const Key('muscle-map-preview'),
                      onTap: onOpenMuscleMap,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: mapWidth,
                              child: bodyMap != null
                                  ? MuscleMap(
                                      setsBySlug: BodyMapVisual.sets(bodyMap!),
                                      colorsBySlug: BodyMapVisual.colors(bodyMap!),
                                      zeroColor: neutralColor,
                                    )
                                  : bodyMapUnavailable
                                      ? MuscleMap(
                                          setsBySlug: const {},
                                          colorsBySlug: const {},
                                          zeroColor: neutralColor,
                                        )
                                      : Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Opacity(
                                              opacity: 0.45,
                                              child: MuscleMap(
                                                setsBySlug: const {},
                                                colorsBySlug: const {},
                                                zeroColor: neutralColor,
                                              ),
                                            ),
                                            const CircularProgressIndicator(),
                                          ],
                                        ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'MUSCLE MAP',
                              style: GymTypography.display(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.muted,
                                letterSpacing: 1.5,
                              ),
                            ),
                            if (bodyMap == null && bodyMapUnavailable) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Muscle map unavailable',
                                textAlign: TextAlign.center,
                                style: GymTypography.body(
                                  fontSize: 11,
                                  color: colors.muted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            const BodyMapLegend(),
                          ],
                        ),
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
}

class _ProgressOverview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return LayoutBuilder(
      builder: (context, constraints) {
        final ringSize = constraints.maxWidth <= 288 ? 44.0 : 52.0;
        return DashboardCard(
          color: colors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(
            children: [
              Text(
                'SAMPLE PREVIEW',
                style: GymTypography.display(fontSize: 9, color: colors.muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: homeProgressMetrics
                    .map((metric) => Expanded(
                      child: ProgressRing(
                        percent: metric.percent,
                        color: metric.colorRole.resolve(colors),
                        label: metric.label,
                        size: ringSize,
                      ),
                    ))
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MuscleFocusCard extends StatelessWidget {
  const _MuscleFocusCard({
    required this.onTap,
    required this.data,
    required this.unavailable,
  });
  final VoidCallback onTap;
  final BodyMapData? data;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DashboardCard(
      key: const Key('muscle-focus-card'),
      onTap: onTap,
      semanticLabel: 'Open expanded weekly muscle map',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DashboardSectionLabel(label: 'Muscle Focus This Week'),
          const SizedBox(height: 10),
          if (data == null)
            Text(
              unavailable ? 'Could not load muscle focus.' : 'Loading muscle focus…',
              style: TextStyle(color: colors.muted),
            )
          else LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 290 ? 2 : 3;
              final itemWidth = (constraints.maxWidth - 8 * (columns - 1)) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 10,
                children: data!.groups.map((item) {
                  final color = BodyMapVisual.colorFor(item.status);
                  final isRest = item.status == 'rest';
                  final labelColor = isRest ? colors.muted : color;
                  final max = data!.groups.fold<int>(
                    0, (n, group) => group.sets > n ? group.sets : n,
                  );
                  return SizedBox(
                    width: itemWidth,
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: isRest
                                ? Border.all(
                                    color: colors.muted.withValues(alpha: .5),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.label.toUpperCase(),
                                      overflow: TextOverflow.ellipsis,
                                      style: GymTypography.display(fontSize: 8, color: colors.text),
                                    ),
                                  ),
                                  Text(
                                    '${item.sets} sets',
                                    style: GymTypography.display(fontSize: 8, color: labelColor),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: max == 0 ? 0 : item.sets / max,
                                  minHeight: 3,
                                  color: color,
                                  backgroundColor: colors.track,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard();
  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DashboardCard(
      color: colors.accent.withValues(alpha: .08),
      borderColor: colors.accent.withValues(alpha: .22),
      child: Row(
        children: [
          Icon(Icons.local_fire_department_rounded, color: colors.accent, size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '14',
                  style: GymTypography.display(
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                Text(
                  'Sample preview · day streak',
                  style: GymTypography.body(fontSize: 10, color: colors.muted),
                ),
              ],
            ),
          ),
          Text(
            'Sample best: 21',
            style: GymTypography.display(fontSize: 10, color: colors.accent),
          ),
        ],
      ),
    );
  }
}
