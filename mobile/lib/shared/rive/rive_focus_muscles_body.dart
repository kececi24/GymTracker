import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import '../../core/widgets/muscle_map.dart';

import 'gymvia_rive_loader.dart';

enum FocusZone {
  chest('focusChest', ['chest']),
  arms('focusArms', ['biceps', 'triceps', 'forearm', 'deltoids']),
  abs('focusAbs', ['abs', 'obliques']),
  back('focusBack', ['upper-back', 'lower-back', 'trapezius', 'neck']),
  legs('focusLegs', [
    'quadriceps',
    'hamstring',
    'adductors',
    'tibialis',
    'calves',
    'gluteal',
  ]);

  const FocusZone(this.riveProperty, this.slugs);
  final String riveProperty;
  final List<String> slugs;
}

/// 5-zone focus muscle selection synced with `FocusMusclesBody` (`0:9200`).
class RiveFocusMusclesBody extends ConsumerStatefulWidget {
  const RiveFocusMusclesBody({
    super.key,
    this.chest = false,
    this.arms = false,
    this.abs = false,
    this.back = false,
    this.legs = false,
    this.width = 140,
    this.height = 220,
    this.onZoneChanged,
    this.semanticLabel = 'Focus muscles silhouette',
  });

  final bool chest;
  final bool arms;
  final bool abs;
  final bool back;
  final bool legs;
  final double width;
  final double height;
  final String semanticLabel;
  final void Function(FocusZone zone, bool selected)? onZoneChanged;

  @override
  ConsumerState<RiveFocusMusclesBody> createState() =>
      _RiveFocusMusclesBodyState();
}

class _RiveFocusMusclesBodyState extends ConsumerState<RiveFocusMusclesBody> {
  GymViaRiveBundle? _boundBundle;
  final _subscriptions = <StreamSubscription<double>>[];
  bool _selected(FocusZone zone) => switch (zone) {
    FocusZone.chest => widget.chest,
    FocusZone.arms => widget.arms,
    FocusZone.abs => widget.abs,
    FocusZone.back => widget.back,
    FocusZone.legs => widget.legs,
  };
  void _unbind() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _unbind();
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.focusMusclesBody);
    if (created == null) return;
    _controller = created;
    _syncZones();
    // The authored silhouette toggles WorkoutVM fields on direct native hits.
    // Feed them back to Flutter so chips, onboarding and the Home preview agree.
    for (final zone in FocusZone.values) {
      final property = created.viewModelInstance?.number(zone.riveProperty);
      if (property == null) continue;
      _subscriptions.add(
        property.valueStream.listen((value) {
          if (!mounted ||
              !identical(_controller, created) ||
              value != property.value ||
              (value != 0) == _selected(zone)) {
            return;
          }
          widget.onZoneChanged?.call(zone, value != 0);
        }),
      );
    }
  }

  void _syncZones() {
    final vmi = _controller?.viewModelInstance;
    if (vmi == null) return;
    vmi.number('focusChest')?.value = widget.chest ? 1.0 : 0.0;
    vmi.number('focusArms')?.value = widget.arms ? 1.0 : 0.0;
    vmi.number('focusAbs')?.value = widget.abs ? 1.0 : 0.0;
    vmi.number('focusBack')?.value = widget.back ? 1.0 : 0.0;
    vmi.number('focusLegs')?.value = widget.legs ? 1.0 : 0.0;
  }

  @override
  void didUpdateWidget(covariant RiveFocusMusclesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chest != widget.chest ||
        oldWidget.arms != widget.arms ||
        oldWidget.abs != widget.abs ||
        oldWidget.back != widget.back ||
        oldWidget.legs != widget.legs) {
      _syncZones();
    }
  }

  @override
  void dispose() {
    _unbind();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = MediaQuery.disableAnimationsOf(context)
        ? null
        : ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final colors = context.gym;

    return Semantics(
      label: widget.semanticLabel,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: controller != null
            ? IgnorePointer(
                ignoring: widget.onZoneChanged == null,
                child: rive.RiveWidget(
                  controller: controller,
                  fit: rive.Fit.contain,
                  keyboardFocus: false,
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.accentHairline, width: 1.2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      for (final side in BodySide.values)
                        Expanded(
                          child: MuscleMap(
                            side: side,
                            tightBounds: true,
                            setsBySlug: const {},
                            zeroColor: colors.muted.withValues(alpha: .3),
                            colorsBySlug: {
                              for (final zone in FocusZone.values)
                                for (final slug in zone.slugs)
                                  slug: _selected(zone)
                                      ? colors.accent
                                      : colors.muted.withValues(alpha: .3),
                            },
                            onMuscleTap: widget.onZoneChanged == null
                                ? null
                                : (slug) {
                                    final zone = FocusZone.values
                                        .where((z) => z.slugs.contains(slug))
                                        .firstOrNull;
                                    if (zone != null) {
                                      widget.onZoneChanged!(
                                        zone,
                                        !_selected(zone),
                                      );
                                    }
                                  },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
