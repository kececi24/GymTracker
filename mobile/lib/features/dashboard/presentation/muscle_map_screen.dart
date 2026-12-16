import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../history/progress_formatters.dart';
import '../../history/progress_repository.dart';
import '../../onboarding/data/onboarding_options.dart';
import '../../profile/unit_preference.dart';
import '../../workouts/workout_repository.dart';
import '../domain/home_models.dart';
import 'details/body_measurement_detail_screens.dart';
import 'details/target_exercises_screen.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/home_widget_zoom_route.dart';
import 'widgets/interactive_muscle_radar_body.dart';

class MuscleMapScreen extends ConsumerStatefulWidget {
  const MuscleMapScreen({
    required this.onBack,
    this.data,
    this.values,
    this.previousMuscles,
    this.periodLabel = 'THIS WEEK',
    this.backLabel = 'Back to home',
    this.showSummary = true,
    this.unavailable = false,
    this.statusMessage,
    this.onDataLoaded,
    this.onRetry,
    this.radarCenterLabel = 'VOLUME',
    this.initialGender = BodyGender.male,
    this.profileName,
    this.heightCm,
    this.weightKg,
    super.key,
  });

  final VoidCallback onBack;
  final BodyMapData? data;
  final List<MuscleFocusValue>? values;
  final List<MuscleCount>? previousMuscles;
  final String periodLabel;
  final String backLabel;
  final bool showSummary;
  final bool unavailable;
  final String? statusMessage;
  final ValueChanged<BodyMapData>? onDataLoaded;
  final VoidCallback? onRetry;
  final String radarCenterLabel;
  final BodyGender initialGender;
  final String? profileName;
  final num? heightCm;
  final num? weightKg;

  @override
  ConsumerState<MuscleMapScreen> createState() => _MuscleMapScreenState();
}

class _MuscleMapScreenState extends ConsumerState<MuscleMapScreen> {
  static const _defaultUnavailableMessage =
      'Muscle map unavailable. Tap to retry.';

  late BodyMapData? _data = widget.data;
  late String? _statusMessage =
      widget.statusMessage ??
      (widget.unavailable ? _defaultUnavailableMessage : null);
  bool _loading = false;
  BodySide _side = BodySide.front;

  @override
  void initState() {
    super.initState();
    if (_data == null &&
        widget.values == null &&
        !widget.unavailable &&
        _statusMessage == null) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final data = await ref
          .read(progressRepositoryProvider)
          .currentWeekBodyMap();
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
          _statusMessage = null;
        });
        widget.onDataLoaded?.call(data);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _data = null;
          _loading = false;
          _statusMessage = _defaultUnavailableMessage;
        });
      }
    }
  }

  bool _targetOpen = false;

  Future<void> _openTarget(BodyMapGroup target) async {
    final id = target.targetId;
    if (_targetOpen || id == null) return;
    _targetOpen = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TargetExercisesScreen(
            target: target,
            loadExercises: () =>
                ref.read(workoutRepositoryProvider).exercisesForTarget(id),
          ),
        ),
      );
    } finally {
      _targetOpen = false;
    }
  }

  void _openPath(String path) {
    final id = BodyMapVisual.targetForPath(path);
    if (id == null) return;
    final target = _data?.groups
        .where((group) => group.targetId == id)
        .firstOrNull;
    if (target != null) _openTarget(target);
  }

  String _muscleMapSemanticsLabel() {
    final sideLabel = _side == BodySide.front ? 'Front' : 'Back';
    final genderLabel = widget.initialGender == BodyGender.male
        ? 'male'
        : 'female';
    final base = '$sideLabel $genderLabel weekly muscle map';
    final data = _data;
    if (data == null) {
      return _loading ? '$base, loading' : base;
    }
    final summary = data.groups
        .map(
          (group) =>
              '${group.label}: ${formatSetCount(group.sets)}, ${BodyMapVisual.statusLabel(group.status)}',
        )
        .join('; ');
    return '$base. $summary';
  }

  void _openHeightDetail(BuildContext badgeContext, bool imperial) {
    Navigator.of(context).push(
      HomeWidgetZoomRoute<void>(
        sourceRect: captureWidgetRect(badgeContext),
        sourceBorderRadius: 8,
        sourceColor: context.gym.card,
        builder: (_) => HeightDetailScreen(
          heightCm: widget.heightCm,
          weightKg: widget.weightKg,
          imperial: imperial,
          profileName: widget.profileName,
        ),
      ),
    );
  }

  void _openWeightDetail(BuildContext badgeContext, bool imperial) {
    Navigator.of(context).push(
      HomeWidgetZoomRoute<void>(
        sourceRect: captureWidgetRect(badgeContext),
        sourceBorderRadius: 8,
        sourceColor: context.gym.card,
        builder: (_) => WeightDetailScreen(
          weightKg: widget.weightKg,
          heightCm: widget.heightCm,
          imperial: imperial,
          profileName: widget.profileName,
        ),
      ),
    );
  }

  Widget _heightRuler(BuildContext context, bool imperial) {
    final colors = context.gym;
    return SizedBox(
      key: const Key('muscle-map-height-ruler'),
      width: 70,
      child: Column(
        children: [
          Text(
            'HEIGHT',
            style: GymTypography.display(
              fontSize: 10,
              color: colors.muted,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: Container(width: 2, color: colors.accent)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Builder(
              builder: (badgeContext) => Semantics(
                button: true,
                label: 'Open height details',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _openHeightDetail(badgeContext, imperial),
                    child: Container(
                      key: const Key('muscle-map-height'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.fill,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.accent),
                      ),
                      child: Text(
                        displayHeight(widget.heightCm, imperial: imperial),
                        textAlign: TextAlign.center,
                        style: GymTypography.body(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: Container(width: 2, color: colors.accent)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.values != null) return _legacyRadar(context);
    final colors = context.gym;
    final neutralColor = BodyMapVisual.neutralFor(Theme.of(context).brightness);
    final imperial = resolveImperialUnits(ref.watch(unitPreferenceProvider));
    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.08),
                  radius: .72,
                  colors: [
                    colors.accent.withValues(alpha: .12),
                    colors.accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              key: const Key('muscle-map-screen'),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        key: const Key('muscle-map-back'),
                        onPressed: widget.onBack,
                        tooltip: widget.backLabel,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: const Icon(Icons.chevron_left),
                        color: colors.text,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.periodLabel,
                              style: GymTypography.display(
                                fontSize: 9,
                                color: colors.accent,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Text(
                              'MUSCLE MAP',
                              style: GymTypography.display(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: colors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _choice(
                        context,
                        'Front',
                        _side == BodySide.front,
                        () => setState(() => _side = BodySide.front),
                      ),
                      _choice(
                        context,
                        'Back',
                        _side == BodySide.back,
                        () => setState(() => _side = BodySide.back),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.profileName?.trim().isNotEmpty == true
                        ? widget.profileName!.trim().split(RegExp(r'\s+')).first
                        : 'Athlete',
                    key: const Key('muscle-map-profile-name'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GymTypography.display(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final screenHeight = MediaQuery.sizeOf(context).height;
                      final targetWidth = (screenHeight * 0.30).clamp(
                        130.0,
                        240.0,
                      );
                      final width = math
                          .min(constraints.maxWidth - 140, targetWidth)
                          .toDouble();
                      final map = MuscleMap(
                        side: _side,
                        gender: widget.initialGender,
                        setsBySlug: _data == null
                            ? const {}
                            : BodyMapVisual.sets(_data!),
                        colorsBySlug: _data == null
                            ? const {}
                            : BodyMapVisual.colors(_data!),
                        zeroColor: neutralColor,
                        onMuscleTap: _data == null ? null : _openPath,
                      );
                      final interactiveMap = Semantics(
                        label: _muscleMapSemanticsLabel(),
                        hint: _data == null
                            ? null
                            : 'Tap a target for its weekly sets and exercises',
                        child: map,
                      );
                      return Column(
                        children: [
                          SizedBox(
                            width: constraints.maxWidth,
                            child: Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                SizedBox(
                                  width: width,
                                  child: _loading && _data == null
                                      ? Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Opacity(
                                              opacity: 0.45,
                                              child: interactiveMap,
                                            ),
                                            const CircularProgressIndicator(),
                                          ],
                                        )
                                      : interactiveMap,
                                ),
                                Positioned(
                                  top: 0,
                                  bottom: 0,
                                  right: 0,
                                  child: _heightRuler(context, imperial),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Builder(
                            builder: (badgeContext) => Semantics(
                              button: true,
                              label: 'Open weight details',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () =>
                                      _openWeightDetail(badgeContext, imperial),
                                  child: Container(
                                    key: const Key('muscle-map-weight'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.fill,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: colors.accent),
                                    ),
                                    child: Text(
                                      displayWeight(
                                        widget.weightKg,
                                        imperial: imperial,
                                      ),
                                      style: GymTypography.body(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: colors.text,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const BodyMapLegend(),
                  if (_data != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      _data!.hasWorkoutHistory
                          ? 'Colors reflect saved sets for the current week.'
                          : 'Start logging workouts to build your muscle map.',
                      textAlign: TextAlign.center,
                      style: GymTypography.body(
                        fontSize: 11,
                        color: colors.muted,
                      ),
                    ),
                  ] else if (!_loading && _statusMessage != null) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      key: const Key('muscle-map-retry'),
                      onPressed: _load,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(_statusMessage!, textAlign: TextAlign.center),
                    ),
                  ],
                  if (_data != null)
                    for (final target in _data!.groups.where(
                      (group) => group.targetId != null,
                    ))
                      ListTile(
                        key: ValueKey('map-target-${target.targetId}'),
                        title: Text(target.label),
                        subtitle: Text(
                          '${formatSetCount(target.sets)} this week ? ${BodyMapVisual.statusLabel(target.status)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openTarget(target),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legacyRadar(BuildContext context) {
    final colors = context.gym;
    final values = widget.values!;
    final orderedGroups = [
      for (final item in values)
        BodyMapGroup(
          item.label,
          item.sets,
          item.sets == 0
              ? 'rest'
              : item.sets <= 5
              ? 'low'
              : item.sets <= 11
              ? 'building'
              : 'strong',
        ),
    ];
    final prevCounts = {
      for (final m in widget.previousMuscles ?? const <MuscleCount>[])
        m.label.trim().toLowerCase(): m.sets,
    };
    final previousSets = prevCounts.isEmpty
        ? null
        : [
            for (final g in orderedGroups)
              prevCounts[g.label.toLowerCase()] ?? 0,
          ];

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          key: const Key('muscle-map-screen'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('muscle-map-back'),
                    onPressed: widget.onBack,
                    tooltip: widget.backLabel,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.chevron_left),
                    color: colors.text,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.periodLabel,
                          style: GymTypography.display(
                            fontSize: 9,
                            color: colors.accent,
                          ),
                        ),
                        Text(
                          'MUSCLE MAP',
                          style: GymTypography.display(
                            fontSize: 24,
                            color: colors.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (widget.statusMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  widget.statusMessage!,
                  textAlign: TextAlign.center,
                  style: GymTypography.body(fontSize: 12, color: colors.muted),
                ),
                if (widget.onRetry != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('muscle-map-retry'),
                    onPressed: widget.onRetry,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              InteractiveMuscleRadarBody(
                groups: orderedGroups,
                previousSets: previousSets,
                ghostLabel: 'Previous period',
                weeklyTargetSets: null,
                centerLabel: widget.radarCenterLabel,
                sectionTitle: 'Muscle Group Volume',
                rowsTitle: 'Sets by Muscle Group',
              ),
              if (widget.showSummary) ...[
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in widget.values!)
                      Chip(
                        label: Text(
                          '${item.label} · ${formatSetCount(item.sets)}',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _choice(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final colors = context.gym;
    return ChoiceChip(
      key: Key('muscle-map-control-${label.toLowerCase()}'),
      label: Text(
        label,
        style: GymTypography.body(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? colors.text : colors.muted,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      checkmarkColor: colors.accent,
      selectedColor: colors.accent.withValues(alpha: .25),
      backgroundColor: colors.fill,
      side: BorderSide(color: selected ? colors.accent : colors.hairline),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
