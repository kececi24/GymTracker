import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/gym_hero_backdrop.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../history/progress_repository.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/dashboard_components.dart';
import 'widgets/home_bento_cards.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.onOpenMuscleMap,
    required this.displayName,
    required this.motivation,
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
    this.bodyGender = BodyGender.male,
    this.onBodyGenderChanged,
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
  final BodyGender bodyGender;
  final ValueChanged<BodyGender>? onBodyGenderChanged;
  final DateTime? now;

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
            onBodyGenderChanged: onBodyGenderChanged,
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
                onTap: onOpenMuscleMap,
                data: bodyMap,
                unavailable: bodyMapUnavailable,
              ),
              const SizedBox(height: 12),
              WeeklyBentoRow(
                summary: summary?.weeklySummary,
                unavailable: summaryUnavailable,
                onOpenProgress: onOpenProgress ?? () {},
              ),
              const SizedBox(height: 12),
              ThisWeekActivityCard(
                summary: summary?.weeklySummary,
                unavailable: summaryUnavailable,
                now: effectiveNow,
              ),
              const SizedBox(height: 12),
              ConsistencyCard(
                consistency: summary?.consistency,
                unavailable: summaryUnavailable,
                onOpenProgress: onOpenProgress ?? () {},
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeHero extends StatefulWidget {
  const _HomeHero({
    required this.displayName,
    required this.motivation,
    required this.bodyMap,
    required this.bodyMapUnavailable,
    required this.streak,
    required this.bodyGender,
    required this.onBodyGenderChanged,
    required this.onOpenMuscleMap,
    this.now,
  });

  final String displayName;
  final String motivation;
  final BodyMapData? bodyMap;
  final bool bodyMapUnavailable;
  final int? streak;
  final BodyGender bodyGender;
  final ValueChanged<BodyGender>? onBodyGenderChanged;
  final DateTime? now;
  final VoidCallback onOpenMuscleMap;

  @override
  State<_HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends State<_HomeHero> {
  late BodyGender _gender = widget.bodyGender;

  @override
  void didUpdateWidget(covariant _HomeHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bodyGender != oldWidget.bodyGender) {
      _gender = widget.bodyGender;
    }
  }

  void _selectGender(BodyGender gender) {
    if (_gender != gender) {
      setState(() => _gender = gender);
    }
    widget.onBodyGenderChanged?.call(gender);
  }

  String get _dateLabel {
    final today = (widget.now ?? DateTime.now()).toLocal();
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
              gender: _gender,
              tightBounds: true,
              setsBySlug: setsBySlug,
              colorsBySlug: colorsBySlug,
              zeroColor: neutralColor,
            ),
            const SizedBox(width: 6),
            MuscleMap(
              key: const Key('home-muscle-map-back'),
              side: BodySide.back,
              gender: _gender,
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
    final trimmedName = widget.displayName.trim();
    final firstName = trimmedName.isEmpty
        ? 'Athlete'
        : trimmedName.split(RegExp(r'\s+')).first;
    final mapWidth = math
        .min(screenSize.width * 0.52, screenSize.height * 0.24)
        .clamp(130.0, 210.0)
        .toDouble();
    final mapHeight = mapWidth * 2;
    final bodyMap = widget.bodyMap;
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
                          //   widget.motivation,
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
                          onTap: widget.onOpenMuscleMap,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: bodyMap != null || widget.bodyMapUnavailable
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
                              onTap: widget.onOpenMuscleMap,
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
                          _BodyGenderToggle(
                            selected: _gender,
                            onChanged: _selectGender,
                          ),
                        ],
                      ),
                      if (bodyMap == null && widget.bodyMapUnavailable) ...[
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

class _BodyGenderToggle extends StatelessWidget {
  const _BodyGenderToggle({required this.selected, required this.onChanged});

  final BodyGender selected;
  final ValueChanged<BodyGender> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _option(context, 'Male', BodyGender.male),
          const SizedBox(width: 4),
          _option(context, 'Female', BodyGender.female),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, String label, BodyGender value) {
    final colors = context.gym;
    final isSelected = selected == value;
    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label muscle map',
      child: InkWell(
        key: Key('home-muscle-map-gender-${value.name}'),
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected
                ? colors.accent.withValues(alpha: .22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? colors.accent : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: GymTypography.body(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? colors.text : colors.muted,
            ),
          ),
        ),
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
                final itemWidth =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: data!.groups.map((item) {
                    final color = BodyMapVisual.colorFor(item.status);
                    final isRest = item.status == 'rest';
                    final labelColor = isRest ? colors.muted : color;
                    final max = data!.groups.fold<int>(
                      0,
                      (n, group) => group.sets > n ? group.sets : n,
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
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      flex: largeText ? 1 : 3,
                                      child: Text(
                                        item.label.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GymTypography.display(
                                          fontSize: 8,
                                          color: colors.text,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      flex: largeText ? 1 : 2,
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 4),
                                        child: Text(
                                          '${item.sets} sets',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                          style: GymTypography.display(
                                            fontSize: 8,
                                            color: labelColor,
                                          ),
                                        ),
                                      ),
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
            const SizedBox(height: 10),
            Text(
              muscleFocusNudge(data!),
              key: const Key('muscle-focus-nudge'),
              style: GymTypography.body(fontSize: 11, color: colors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
