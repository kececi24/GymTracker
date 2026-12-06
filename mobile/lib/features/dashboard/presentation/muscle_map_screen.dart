import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/gym_theme.dart';
import '../../../core/theme/gym_typography.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../history/progress_repository.dart';
import '../domain/home_models.dart';
import 'widgets/body_map_visual.dart';
import 'widgets/dashboard_components.dart';

class MuscleMapScreen extends ConsumerStatefulWidget {
  const MuscleMapScreen({
    required this.onBack,
    this.data,
    this.values,
    this.periodLabel = 'THIS WEEK',
    this.backLabel = 'Back to home',
    this.showSummary = true,
    this.statusMessage,
    super.key,
  });

  final VoidCallback onBack;
  final BodyMapData? data;
  final List<MuscleFocusValue>? values;
  final String periodLabel;
  final String backLabel;
  final bool showSummary;
  final String? statusMessage;

  @override
  ConsumerState<MuscleMapScreen> createState() => _MuscleMapScreenState();
}

class _MuscleMapScreenState extends ConsumerState<MuscleMapScreen> {
  late BodyMapData? _data = widget.data;
  late String? _statusMessage = widget.statusMessage;
  BodySide _side = BodySide.front;
  BodyGender _gender = BodyGender.male;

  @override
  void initState() {
    super.initState();
    if (_data == null && widget.values == null) _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(progressRepositoryProvider).currentWeekBodyMap();
      if (mounted) {
        setState(() {
          _data = data;
          _statusMessage = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _data = null;
          _statusMessage = 'Muscle map unavailable. Tap to retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.values != null) return _legacyRadar(context);
    final colors = context.gym;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.background),
      child: Stack(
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
                      _choice(context, 'Front', _side == BodySide.front,
                          () => setState(() => _side = BodySide.front)),
                      _choice(context, 'Back', _side == BodySide.back,
                          () => setState(() => _side = BodySide.back)),
                      _choice(context, 'Male', _gender == BodyGender.male,
                          () => setState(() => _gender = BodyGender.male)),
                      _choice(context, 'Female', _gender == BodyGender.female,
                          () => setState(() => _gender = BodyGender.female)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_data != null)
                    Center(
                      child: SizedBox(
                        width: 220,
                        child: MuscleMap(
                          side: _side,
                          gender: _gender,
                          setsBySlug: BodyMapVisual.sets(_data!),
                          colorsBySlug: BodyMapVisual.colors(_data!),
                          zeroColor: BodyMapVisual.neutral,
                          onMuscleTap: (slug) {
                            final entry = BodyMapVisual.slugsByGroup.entries
                                .where((item) => item.value.contains(slug))
                                .firstOrNull;
                            if (entry == null) return;
                            final group = _data!.groups
                                .where((item) => item.label == entry.key)
                                .firstOrNull;
                            if (group == null) return;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('${entry.key}: ${group.sets} sets this week'),
                            ));
                          },
                        ),
                      ),
                    )
                  else SizedBox(
                    height: 360,
                    child: Center(
                      child: _statusMessage == null
                          ? const CircularProgressIndicator()
                          : TextButton(
                              onPressed: _load,
                              child: Text(_statusMessage!),
                            ),
                    ),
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
                      style: GymTypography.body(fontSize: 11, color: colors.muted),
                    ),
                  ],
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
    return ColoredBox(
      color: colors.background,
      child: SafeArea(
        child: SingleChildScrollView(
          key: const Key('muscle-map-screen'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Column(
            children: [
              Row(children: [
                IconButton(
                  key: const Key('muscle-map-back'),
                  onPressed: widget.onBack,
                  tooltip: widget.backLabel,
                  icon: const Icon(Icons.chevron_left),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.periodLabel,
                      style: GymTypography.display(fontSize: 9, color: colors.accent)),
                  Text('MUSCLE MAP',
                      style: GymTypography.display(fontSize: 24, color: colors.text)),
                ]),
              ]),
              const SizedBox(height: 30),
              LayoutBuilder(builder: (context, constraints) => RadarChart(
                data: widget.values!,
                size: (constraints.maxWidth - 12).clamp(0.0, 342.0).toDouble(),
              )),
              if (widget.statusMessage != null)
                Text(widget.statusMessage!,
                    style: GymTypography.body(fontSize: 12, color: colors.muted)),
              if (widget.showSummary)
                Wrap(spacing: 8, children: [
                  for (final item in widget.values!)
                    Chip(label: Text('${item.label} · ${item.sets} sets')),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _choice(BuildContext context, String label, bool selected, VoidCallback onTap) {
    final colors = context.gym;
    return ChoiceChip(
      label: Text(label, style: GymTypography.body(fontSize: 11)),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: colors.accent.withValues(alpha: .25),
      backgroundColor: colors.fill,
      side: BorderSide(color: selected ? colors.accent : colors.hairline),
    );
  }
}
