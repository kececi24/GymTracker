import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/gym_hero_backdrop.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../history/progress_repository.dart';
import '../domain/home_metrics.dart';
import 'details/last_30_days_detail_screen.dart';
import 'details/muscle_focus_detail_screen.dart';
import 'details/this_week_sets_detail_screen.dart';
import 'details/training_output_detail_screen.dart';
import 'details/volume_detail_screen.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/consistency_card.dart';
import 'widgets/dashboard_components.dart';
import 'widgets/home_smart_banners.dart';
import 'widgets/home_widget_zoom_route.dart';
import 'widgets/this_week_activity_card.dart';
import 'widgets/today_workout_card.dart';
import 'widgets/weekly_bento_row.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.onOpenMuscleMap,
    required this.displayName,
    this.motivation = '',
    required this.bodyMap,
    required this.bodyMapUnavailable,
    required this.streak,
    this.summary,
    this.summaryUnavailable = false,
    this.pendingSyncCount = 0,
    this.syncing = false,
    this.respondingInvitationId,
    this.onSyncNow,
    this.onRespondInvitation,
    this.onStartScheduled,
    this.onStartProgram,
    this.onOpenWorkouts,
    this.onOpenPlan,
    this.onOpenProgress,
    this.onOpenMuscleFocus,
    this.onOpenVolume,
    this.onOpenTrainingOutput,
    this.onOpenWeekActivity,
    this.onOpenConsistency,
    this.accountCreatedAtUtc,
    this.bodyGender = BodyGender.male,
    this.now,
    super.key,
  });

  final VoidCallback onOpenMuscleMap;
  final String displayName;
  final String motivation;
  final BodyMapData? bodyMap;
  final bool bodyMapUnavailable;
  final int? streak;
  final HomeSummaryData? summary;
  final bool summaryUnavailable;
  final int pendingSyncCount;
  final bool syncing;
  final String? respondingInvitationId;
  final VoidCallback? onSyncNow;
  final void Function(String invitationId, String decision)?
  onRespondInvitation;
  final ValueChanged<HomeTodaySession>? onStartScheduled;
  final ValueChanged<HomeTodaySession>? onStartProgram;
  final VoidCallback? onOpenWorkouts;
  final VoidCallback? onOpenPlan;
  final VoidCallback? onOpenProgress;
  final ValueChanged<Rect?>? onOpenMuscleFocus;
  final ValueChanged<Rect?>? onOpenVolume;
  final ValueChanged<Rect?>? onOpenTrainingOutput;
  final ValueChanged<Rect?>? onOpenWeekActivity;
  final ValueChanged<Rect?>? onOpenConsistency;
  final DateTime? accountCreatedAtUtc;
  final BodyGender bodyGender;
  final DateTime? now;

  void _pushZoomDetail(
    BuildContext context,
    Rect? sourceRect,
    WidgetBuilder builder,
  ) {
    Navigator.of(context).push(
      HomeWidgetZoomRoute<void>(
        sourceRect: sourceRect,
        sourceColor: context.gym.card,
        builder: builder,
      ),
    );
  }

  void _showDetailSheet(
    BuildContext context, {
    required WidgetBuilder builder,
    required double preferredHeight,
  }) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss details',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (routeContext, animation, secondaryAnimation) {
        final dark = Theme.of(routeContext).brightness == Brightness.dark;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final progress = MediaQuery.disableAnimationsOf(context)
                ? 1.0
                : Curves.easeOutCubic.transform(animation.value);
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    key: const Key('home-detail-backdrop'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(routeContext).pop(),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 5 * progress,
                        sigmaY: 5 * progress,
                      ),
                      child: ColoredBox(
                        color: Colors.black.withValues(
                          alpha: (dark ? .42 : .30) * progress,
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      MediaQuery.sizeOf(context).height * (1 - progress),
                    ),
                    child: SizedBox(
                      height: math.min(
                        MediaQuery.sizeOf(context).height * .74,
                        preferredHeight,
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        child: builder(routeContext),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final pendingInvitations =
        summary?.pendingInvitations ?? const <HomePendingInvitation>[];
    return CustomScrollView(
      key: const Key('home-screen'),
      slivers: [
        SliverToBoxAdapter(
          child: _HomeHero(
            displayName: displayName,
            motivation: motivation,
            bodyMap: bodyMap,
            bodyMapUnavailable: bodyMapUnavailable,
            streak: streak,
            now: effectiveNow,
            bodyGender: bodyGender,
            onOpenMuscleMap: onOpenMuscleMap,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
          sliver: SliverList.list(
            children: [
              if (pendingInvitations.isNotEmpty || pendingSyncCount > 0)
                HomeSmartBanners(
                  pendingInvitations: pendingInvitations,
                  pendingSyncCount: pendingSyncCount,
                  syncing: syncing,
                  respondingInvitationId: respondingInvitationId,
                  onSyncNow: onSyncNow ?? () {},
                  onRespondInvitation: onRespondInvitation ?? (_, _) {},
                ),
              TodayWorkoutCard(
                session: summary?.todaySession,
                hasWorkoutHistory: bodyMap?.hasWorkoutHistory ?? false,
                unavailable: summaryUnavailable,
                onStartScheduled: onStartScheduled ?? (_) {},
                onStartProgram: onStartProgram ?? (_) {},
                onOpenWorkouts: onOpenWorkouts ?? () {},
                onOpenPlan: onOpenPlan ?? () {},
                onOpenProgress: onOpenProgress ?? () {},
              ),
              const SizedBox(height: 12),
              _MuscleFocusCard(
                onTap: (rect) {
                  if (onOpenMuscleFocus != null) {
                    onOpenMuscleFocus!(rect);
                    return;
                  }
                  _pushZoomDetail(
                    context,
                    rect,
                    (_) => MuscleFocusDetailScreen(
                      data: bodyMap,
                      unavailable: bodyMapUnavailable,
                    ),
                  );
                },
                data: bodyMap,
                unavailable: bodyMapUnavailable,
              ),
              const SizedBox(height: 12),
              WeeklyBentoRow(
                summary: summary?.weeklySummary,
                unavailable: summaryUnavailable,
                onOpenVolume: (rect) {
                  if (onOpenVolume != null) {
                    onOpenVolume!(rect);
                    return;
                  }
                  _showDetailSheet(
                    context,
                    preferredHeight: 620,
                    builder: (_) => VolumeDetailScreen(
                      summary: summary?.weeklySummary,
                      unavailable: summaryUnavailable,
                      now: effectiveNow,
                      onOpenWorkouts: onOpenProgress,
                      asSheet: true,
                    ),
                  );
                },
                onOpenTrainingOutput: (rect) {
                  if (onOpenTrainingOutput != null) {
                    onOpenTrainingOutput!(rect);
                    return;
                  }
                  _showDetailSheet(
                    context,
                    preferredHeight: 580,
                    builder: (_) => TrainingOutputDetailScreen(
                      summary: summary?.weeklySummary,
                      unavailable: summaryUnavailable,
                      asSheet: true,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              ThisWeekActivityCard(
                summary: summary?.weeklySummary,
                unavailable: summaryUnavailable,
                now: effectiveNow,
                onOpenWeekActivity: (rect) {
                  if (onOpenWeekActivity != null) {
                    onOpenWeekActivity!(rect);
                    return;
                  }
                  _showDetailSheet(
                    context,
                    preferredHeight: 440,
                    builder: (_) => ThisWeekSetsDetailScreen(
                      summary: summary?.weeklySummary,
                      unavailable: summaryUnavailable,
                      now: effectiveNow,
                      asSheet: true,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              ConsistencyCard(
                consistency: summary?.consistency,
                unavailable: summaryUnavailable,
                accountCreatedAtUtc: accountCreatedAtUtc,
                now: effectiveNow,
                onOpenConsistency: (rect) {
                  if (onOpenConsistency != null) {
                    onOpenConsistency!(rect);
                    return;
                  }
                  _showDetailSheet(
                    context,
                    preferredHeight: 500,
                    builder: (_) => Last30DaysDetailScreen(
                      consistency: summary?.consistency,
                      unavailable: summaryUnavailable,
                      accountCreatedAtUtc: accountCreatedAtUtc,
                      now: effectiveNow,
                      asSheet: true,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.displayName,
    required this.motivation,
    required this.bodyMap,
    required this.bodyMapUnavailable,
    required this.streak,
    required this.bodyGender,
    required this.onOpenMuscleMap,
    this.now,
  });

  final String displayName;
  final String motivation;
  final BodyMapData? bodyMap;
  final bool bodyMapUnavailable;
  final int? streak;
  final BodyGender bodyGender;
  final DateTime? now;
  final VoidCallback onOpenMuscleMap;

  String get _dateLabel {
    final today = (now ?? DateTime.now()).toLocal();
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[today.weekday - 1]}, ${months[today.month - 1]} ${today.day}';
  }

  Widget _buildDualMuscleMap({
    required double mapHeight,
    required Map<String, num> setsBySlug,
    required Map<String, Color> colorsBySlug,
    required Color neutralColor,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        height: mapHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            MuscleMap(
              key: const Key('home-muscle-map-front'),
              side: BodySide.front,
              gender: bodyGender,
              tightBounds: true,
              setsBySlug: setsBySlug,
              colorsBySlug: colorsBySlug,
              zeroColor: neutralColor,
            ),
            const SizedBox(width: 6),
            MuscleMap(
              key: const Key('home-muscle-map-back'),
              side: BodySide.back,
              gender: bodyGender,
              tightBounds: true,
              setsBySlug: setsBySlug,
              colorsBySlug: colorsBySlug,
              zeroColor: neutralColor,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final neutralColor = BodyMapVisual.neutralFor(Theme.of(context).brightness);
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.width <= 340;
    final trimmedName = displayName.trim();
    final firstName = trimmedName.isEmpty
        ? 'Athlete'
        : trimmedName.split(RegExp(r'\s+')).first;
    final mapWidth = math
        .min(screenSize.width * 0.52, screenSize.height * 0.24)
        .clamp(130.0, 210.0)
        .toDouble();
    final mapHeight = mapWidth * 2;
    final bodyMap = this.bodyMap;
    final setsBySlug = bodyMap == null
        ? const <String, num>{}
        : BodyMapVisual.sets(bodyMap);
    final colorsBySlug = bodyMap == null
        ? const <String, Color>{}
        : BodyMapVisual.colors(bodyMap);
    final dualMaps = _buildDualMuscleMap(
      mapHeight: mapHeight,
      setsBySlug: setsBySlug,
      colorsBySlug: colorsBySlug,
      neutralColor: neutralColor,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 400),
      child: Stack(
        children: [
          const Positioned.fill(child: GymHeroBackdrop(showAccentGlow: true)),
          SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GYMTRACKER',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GymTypography.display(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: colors.accent,
                                    letterSpacing: 2.0,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _dateLabel,
                                  key: const Key('home-date-label'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GymTypography.body(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: colors.text.withValues(alpha: .72),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 40,
                            height: 40,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.accent.withValues(alpha: .055),
                              border: Border.all(
                                color: colors.accent,
                                width: 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colors.accent.withValues(alpha: .26),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/biceps_logo.webp',
                              fit: BoxFit.contain,
                            ),
                          ),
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
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: 'Open expanded weekly muscle map',
                        child: InkWell(
                          key: const Key('muscle-map-preview'),
                          onTap: onOpenMuscleMap,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: bodyMap != null || bodyMapUnavailable
                                ? dualMaps
                                : Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Opacity(opacity: 0.45, child: dualMaps),
                                      const CircularProgressIndicator(),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          Semantics(
                            button: true,
                            container: true,
                            excludeSemantics: true,
                            label: 'Open muscle map',
                            child: InkWell(
                              onTap: onOpenMuscleMap,
                              borderRadius: BorderRadius.circular(8),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      'MUSCLE MAP',
                                      style: GymTypography.display(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: colors.muted,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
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
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: BodyMapLegend(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MuscleFocusCard extends StatelessWidget {
  const _MuscleFocusCard({
    required this.onTap,
    required this.data,
    required this.unavailable,
  });
  final ValueChanged<Rect?> onTap;
  final BodyMapData? data;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final brightness = Theme.of(context).brightness;
    return Builder(
      builder: (cardContext) => DashboardCard(
        key: const Key('muscle-focus-card'),
        onTap: () => onTap(captureWidgetRect(cardContext)),
        padding: const EdgeInsets.all(18),
        semanticLabel: 'Open weekly muscle focus details',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardSectionLabel(
              label: 'Muscle Focus This Week',
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 14),
            if (data == null)
              Text(
                unavailable
                    ? 'Could not load muscle focus.'
                    : 'Loading muscle focus…',
                style: TextStyle(color: colors.muted),
              )
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                  final columns = largeText
                      ? (constraints.maxWidth < 290 ? 1 : 2)
                      : (constraints.maxWidth < 290 ? 2 : 3);
                  const spacing = 10.0;
                  final itemWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;
                  final maxSets = data!.groups.fold<int>(
                    0,
                    (n, group) => group.sets > n ? group.sets : n,
                  );
                  return Wrap(
                    spacing: spacing,
                    runSpacing: 14,
                    children: data!.groups.map((item) {
                      final color = BodyMapVisual.muscleColor(
                        item.label,
                        brightness,
                      );
                      final setsColor = item.sets > 0
                          ? color
                          : color.withValues(alpha: 0.78);
                      return Container(
                        key: Key(
                          'muscle-focus-item-${item.label.toLowerCase()}',
                        ),
                        width: itemWidth,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: color.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    item.label.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GymTypography.display(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: colors.text,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              '${item.sets} sets',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.display(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: setsColor,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: maxSets == 0 ? 0 : item.sets / maxSets,
                                minHeight: 6,
                                color: color,
                                backgroundColor: color.withValues(alpha: 0.18),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 14),
              Text(
                muscleFocusNudge(data!),
                key: const Key('muscle-focus-nudge'),
                style: GymTypography.body(fontSize: 12, color: colors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
