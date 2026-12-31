import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import '../widgets/gymvia/tactile_pressable.dart';
import 'gymvia_rive_loader.dart';

/// Rest timer states matching `WorkoutVM.restMode` (`0:203`).
enum RiveRestTimerState {
  ready(0),
  active(1),
  paused(2),
  done(3);

  const RiveRestTimerState(this.modeValue);
  final int modeValue;
}

/// Animated countdown rest timer card backed by `RestTimerCard` (`0:2500`).
class RiveRestTimerCard extends ConsumerStatefulWidget {
  const RiveRestTimerCard({
    super.key,
    required this.state,
    this.getReady = false,
    this.secondsRemaining,
    this.totalSeconds,
    this.restartSignal = 0,
    this.extendSignal = 0,
    this.fallbackLabel,
    this.width = 353,
    this.height = 72,
    this.onTap,
  });

  final RiveRestTimerState state;
  final bool getReady;

  /// When provided, use the Flutter-owned workout deadline. The exported demo
  /// artboard contains a fixed 12-second text track; never expose that as the
  /// user's prescribed rest. Only its animated centre is decorative here.
  final int? secondsRemaining;
  final int? totalSeconds;
  final int restartSignal;
  final int extendSignal;
  final String? fallbackLabel;
  final double width;
  final double height;
  final VoidCallback? onTap;

  @override
  ConsumerState<RiveRestTimerCard> createState() => _RiveRestTimerCardState();
}

class _RiveRestTimerCardState extends ConsumerState<RiveRestTimerCard> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.restTimerCard);
    if (created == null) return;
    _controller = created;
    _syncState();
  }

  void _syncState() {
    final vmi = _controller?.viewModelInstance;
    if (vmi == null) return;
    vmi.number('restMode')?.value = widget.state.modeValue.toDouble();
    vmi.boolean('restGetReady')?.value = widget.getReady;
  }

  @override
  void didUpdateWidget(covariant RiveRestTimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.getReady != widget.getReady) {
      _syncState();
    }
    if (widget.restartSignal != oldWidget.restartSignal) {
      _controller?.viewModelInstance?.trigger('restRestartTrigger')?.trigger();
    }
    if (widget.extendSignal != oldWidget.extendSignal) {
      _controller?.viewModelInstance?.trigger('restExtendTrigger')?.trigger();
    }
  }

  @override
  void dispose() {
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

    if (widget.secondsRemaining case final remaining?) {
      final total = widget.totalSeconds ?? 0;
      final tint = widget.getReady ? colors.amber : colors.accent;
      final label = widget.getReady
          ? 'GET READY!'
          : switch (widget.state) {
              RiveRestTimerState.ready => 'Rest starts after a set',
              RiveRestTimerState.active => 'Rest timer',
              RiveRestTimerState.paused => 'Rest paused',
              RiveRestTimerState.done => 'Rest complete',
            };
      final time =
          '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}';
      return Semantics(
        label: label,
        value: '$remaining seconds remaining',
        child: ExcludeSemantics(
          child: Row(
            children: [
              SizedBox.square(
                dimension: 48,
                child: AnimatedScale(
                  scale:
                      widget.getReady &&
                          remaining.isOdd &&
                          !MediaQuery.disableAnimationsOf(context)
                      ? 1.1
                      : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: kGymViaEaseOut,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.square(
                        dimension: 42,
                        child: CircularProgressIndicator(
                          value: total > 0
                              ? (remaining / total).clamp(0.0, 1.0)
                              : 0,
                          strokeWidth: 4,
                          backgroundColor: colors.track,
                          color: tint,
                        ),
                      ),
                      if (controller == null ||
                          MediaQuery.disableAnimationsOf(context))
                        Icon(Icons.timer_outlined, size: 21, color: tint)
                      else
                        // RingSlot center (x=39,y=36) inside the 353x72 authored artboard.
                        ClipOval(
                          child: SizedBox.square(
                            dimension: 18,
                            child: OverflowBox(
                              alignment: Alignment.topLeft,
                              minWidth: 353,
                              maxWidth: 353,
                              minHeight: 72,
                              maxHeight: 72,
                              child: Transform.translate(
                                offset: const Offset(-30, -27),
                                child: IgnorePointer(
                                  child: rive.RiveWidget(
                                    controller: controller,
                                    fit: rive.Fit.contain,
                                    keyboardFocus: false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: widget.getReady ? tint : colors.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      time,
                      key: const Key('rest-time'),
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget content = SizedBox(
      width: widget.width,
      height: widget.height,
      child: controller != null
          ? rive.RiveWidget(
              controller: controller,
              fit: rive.Fit.contain,
              keyboardFocus: false,
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: widget.getReady
                    ? colors.amber.withValues(alpha: 0.14)
                    : colors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.getReady ? colors.amber : colors.accentHairline,
                  width: 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          color: widget.getReady ? colors.amber : colors.accent,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          widget.fallbackLabel ??
                              (widget.getReady ? 'GET READY!' : 'Rest Timer'),
                          style: TextStyle(
                            color: colors.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      widget.state.name.toUpperCase(),
                      style: TextStyle(
                        color: colors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: content,
      );
    }

    return Semantics(
      label: widget.fallbackLabel ?? 'Rest timer',
      button: widget.onTap != null,
      child: content,
    );
  }
}
