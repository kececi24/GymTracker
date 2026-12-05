import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../data/home_demo_data.dart';
import '../domain/home_models.dart';
import 'widgets/anatomy_model_view.dart';
import 'widgets/dashboard_components.dart';

typedef AnatomyBuilder =
    Widget Function(BuildContext context, BodyMeasurements measurements);

class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.completedWorkoutIndexes,
    required this.measurements,
    required this.showMorphControls,
    required this.onToggleWorkout,
    required this.onMeasurementsChanged,
    required this.onMorphControlsChanged,
    required this.onOpenMuscleMap,
    this.muscleFocus = const [],
    this.anatomyBuilder,
    super.key,
  });

  final Set<int> completedWorkoutIndexes;
  final BodyMeasurements measurements;
  final bool showMorphControls;
  final ValueChanged<int> onToggleWorkout;
  final ValueChanged<BodyMeasurements> onMeasurementsChanged;
  final ValueChanged<bool> onMorphControlsChanged;
  final VoidCallback onOpenMuscleMap;
  final List<MuscleFocusValue> muscleFocus;
  final AnatomyBuilder? anatomyBuilder;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: const Key('home-screen'),
      slivers: [
        SliverToBoxAdapter(
          child: _HomeHero(
            measurements: measurements,
            showMorphControls: showMorphControls,
            onMorphControlsChanged: onMorphControlsChanged,
            onOpenMuscleMap: onOpenMuscleMap,
            muscleFocus: muscleFocus,
            anatomyBuilder: anatomyBuilder,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
          sliver: SliverList.list(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: showMorphControls
                    ? Padding(
                        key: const ValueKey('morph-panel'),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MorphologyPanel(
                          measurements: measurements,
                          onChanged: onMeasurementsChanged,
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('morph-hidden')),
              ),
              _ProgressOverview(),
              const SizedBox(height: 12),
              _MuscleFocusCard(onTap: onOpenMuscleMap, values: muscleFocus),
              const SizedBox(height: 16),
              DashboardSectionLabel(
                label: "Today's Lifts",
                trailing: Text(
                  '${completedWorkoutIndexes.length}/${homeWorkouts.length} done',
                  key: const Key('workout-completion-count'),
                  style: GymTypography.body(
                    fontSize: 11,
                    color: context.gym.accent,
                  ),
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
                    const DashboardSectionLabel(label: 'This Week'),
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
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.measurements,
    required this.showMorphControls,
    required this.onMorphControlsChanged,
    required this.onOpenMuscleMap,
    required this.muscleFocus,
    required this.anatomyBuilder,
  });

  final BodyMeasurements measurements;
  final bool showMorphControls;
  final ValueChanged<bool> onMorphControlsChanged;
  final VoidCallback onOpenMuscleMap;
  final List<MuscleFocusValue> muscleFocus;
  final AnatomyBuilder? anatomyBuilder;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final compact = MediaQuery.sizeOf(context).width <= 340;
    return SizedBox(
      height: 430,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [colors.heroStart, colors.heroEnd],
                ),
              ),
              child: CustomPaint(painter: _HeroGridPainter(colors.accent)),
            ),
          ),
          Positioned(
            width: 240,
            height: 290,
            left: (MediaQuery.sizeOf(context).width - 240) / 2,
            bottom: -10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: 0.18),
                    blurRadius: 60,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child:
                  anatomyBuilder?.call(context, measurements) ??
                  AnatomyModelView(measurements: measurements),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                child: Column(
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
                                  fontSize: 12,
                                  color: colors.accent,
                                  letterSpacing: 1.7,
                                ),
                              ),
                              Text(
                                'Day 14 · Fri Aug 22',
                                style: GymTypography.body(
                                  fontSize: 10,
                                  color: colors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('morph-toggle'),
                          onPressed: () =>
                              onMorphControlsChanged(!showMorphControls),
                          style: TextButton.styleFrom(
                            foregroundColor: showMorphControls
                                ? Colors.white
                                : colors.text,
                            backgroundColor: showMorphControls
                                ? colors.accent
                                : colors.fill,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            side: BorderSide(
                              color: colors.accent.withValues(alpha: 0.3),
                            ),
                            shape: const StadiumBorder(),
                          ),
                          icon: Icon(
                            showMorphControls ? Icons.close : Icons.tune,
                            size: 13,
                          ),
                          label: Text(
                            showMorphControls ? 'CLOSE' : 'MORPH',
                            style: GymTypography.display(
                              fontSize: 10,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: compact ? 108 : 140,
                          padding: const EdgeInsets.only(top: 5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'CRUSH\n',
                                      style: GymTypography.display(
                                        color: colors.text,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'YOUR\n',
                                      style: GymTypography.display(
                                        color: colors.accent,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'LIMITS',
                                      style: GymTypography.display(
                                        color: colors.text,
                                      ),
                                    ),
                                  ],
                                ),
                                style: GymTypography.display(
                                  fontSize: compact ? 30 : 35,
                                  fontWeight: FontWeight.w700,
                                  height: 1.02,
                                  letterSpacing: -0.35,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SizedBox(
                                width: compact ? 106 : 140,
                                child: Text(
                                  "78% through today's program.",
                                  style: GymTypography.body(
                                    fontSize: 10,
                                    color: colors.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Semantics(
                          button: true,
                          label: 'Open expanded muscle map',
                          child: InkWell(
                            key: const Key('muscle-map-preview'),
                            onTap: onOpenMuscleMap,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Column(
                                children: [
                                  if (muscleFocus.isEmpty)
                                    SizedBox(width: compact ? 112 : 136, height: compact ? 112 : 136,
                                      child: Center(child: Text('Unavailable', style: TextStyle(color: colors.muted, fontSize: 11))))
                                  else RadarChart(
                                    data: muscleFocus,
                                    size: compact ? 112 : 136,
                                  ),
                                  Text(
                                    'MUSCLE MAP',
                                    style: GymTypography.display(
                                      fontSize: 9,
                                      color: colors.muted,
                                      letterSpacing: 0.7,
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
          ),
          Positioned(
            left: 16,
            bottom: 20,
            child: const Row(
              children: [
                MetricBadge(value: '2,140', unit: 'kcal'),
                SizedBox(width: 7),
                MetricBadge(value: '1h 22m', unit: 'active'),
                SizedBox(width: 7),
                MetricBadge(value: '♥ 94', unit: 'avg bpm'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroGridPainter extends CustomPainter {
  const _HeroGridPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.055)
      ..strokeWidth = 1;
    const spacing = 38.0;
    for (var x = 0.0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroGridPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

class _MorphologyPanel extends StatelessWidget {
  const _MorphologyPanel({required this.measurements, required this.onChanged});

  final BodyMeasurements measurements;
  final ValueChanged<BodyMeasurements> onChanged;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      borderColor: context.gym.accent.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '3D MODEL PARAMETRIC MORPH',
            style: GymTypography.display(
              fontSize: 11,
              color: context.gym.accent,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          MorphSlider(
            label: 'Biceps (Arms)',
            value: measurements.biceps,
            min: 28,
            max: 48,
            onChanged: (value) =>
                onChanged(measurements.copyWith(biceps: value)),
          ),
          MorphSlider(
            label: 'Chest & Torso',
            value: measurements.chest,
            min: 85,
            max: 130,
            onChanged: (value) =>
                onChanged(measurements.copyWith(chest: value)),
          ),
          MorphSlider(
            label: 'Height',
            value: measurements.height,
            min: 160,
            max: 205,
            onChanged: (value) =>
                onChanged(measurements.copyWith(height: value)),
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
          child: Row(
            children: homeProgressMetrics
                .map(
                  (metric) => Expanded(
                    child: ProgressRing(
                      percent: metric.percent,
                      color: metric.colorRole.resolve(colors),
                      label: metric.label,
                      size: ringSize,
                    ),
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }
}

class _MuscleFocusCard extends StatelessWidget {
  const _MuscleFocusCard({required this.onTap, required this.values});

  final VoidCallback onTap;
  final List<MuscleFocusValue> values;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DashboardCard(
      key: const Key('muscle-focus-card'),
      onTap: onTap,
      semanticLabel: 'Open expanded weekly muscle focus chart',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DashboardSectionLabel(label: 'Muscle Focus This Week'),
          const SizedBox(height: 10),
          if (values.isEmpty)
            Text('Could not load muscle focus.', style: TextStyle(color: colors.muted))
          else LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - 16) / 3;
              return Wrap(
                spacing: 8,
                runSpacing: 10,
                children: values.map((item) {
                  final color = item.colorRole.resolve(colors);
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
                                      item.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: GymTypography.display(
                                        fontSize: 8,
                                        color: colors.text,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${item.sets} sets',
                                    style: GymTypography.display(
                                      fontSize: 8,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: item.value / 100,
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
      color: colors.accent.withValues(alpha: 0.08),
      borderColor: colors.accent.withValues(alpha: 0.22),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.35),
                  blurRadius: 18,
                ),
              ],
            ),
            child: const Icon(
              Icons.local_fire_department_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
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
                    height: 1,
                  ),
                ),
                Text(
                  'Day streak — crushing it!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.body(fontSize: 10, color: colors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Best: 21',
            style: GymTypography.display(fontSize: 10, color: colors.accent),
          ),
        ],
      ),
    );
  }
}
