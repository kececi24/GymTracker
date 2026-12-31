import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import '../../core/theme/gym_theme.dart';
import 'gymvia_rive_loader.dart';

/// All 19 front-facing poses authored inside `GimoMascot` (`0:1000`),
/// mapped 1:1 to `WorkoutVM.gimoState` (`0:201`).
enum GimoPose {
  idle(0),
  flex(1),
  setComplete(2),
  rest(3),
  celebrate(4),
  getReady(5),
  wave(6),
  chestPound(7),
  thinking(8),
  sleepy(9),
  thumbsUp(10),
  dumbbell(11),
  trophy(12),
  point(13),
  sadSlump(14),
  fireOverdrive(15),
  dumbbellCurl(16),
  hspuKnuckle(17),
  hspuPalms(18);

  const GimoPose(this.stateValue);
  final int stateValue;
}

/// Reusable animated `GimoMascot` (`0:1000`) widget synced to [gymPaletteProvider].
///
/// Increment any `*Signal` counter to fire one-shot Rive triggers (`flex`,
/// `backflip`, `runGoal`, `heavyPr`) declaratively from Flutter state.
class GimoMascotView extends ConsumerStatefulWidget {
  const GimoMascotView({
    super.key,
    this.pose = GimoPose.idle,
    this.size = 96,
    this.flexSignal = 0,
    this.backflipSignal = 0,
    this.runGoalSignal = 0,
    this.heavyPrSignal = 0,
    this.fit = rive.Fit.contain,
    this.onTap,
    this.semanticLabel = 'Gimo mascot',
  });

  final GimoPose pose;
  final double size;
  final int flexSignal;
  final int backflipSignal;
  final int runGoalSignal;
  final int heavyPrSignal;
  final rive.Fit fit;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  ConsumerState<GimoMascotView> createState() => _GimoMascotViewState();
}

class _GimoMascotViewState extends ConsumerState<GimoMascotView> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.gimoMascot);
    if (created == null) return;
    _controller = created;
    _syncPose();
  }

  void _syncPose() {
    final vmi = _controller?.viewModelInstance;
    if (vmi == null) return;
    vmi.number('gimoState')?.value = widget.pose.stateValue.toDouble();
  }

  void _fireTrigger(String name) {
    final vmi = _controller?.viewModelInstance;
    if (vmi == null) return;
    vmi.trigger(name)?.trigger();
  }

  @override
  void didUpdateWidget(covariant GimoMascotView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _syncPose();
    }
    if (widget.flexSignal != oldWidget.flexSignal) {
      _fireTrigger('gimoFlexTrigger');
    }
    if (widget.backflipSignal != oldWidget.backflipSignal) {
      _fireTrigger('gimoBackflipTrigger');
    }
    if (widget.runGoalSignal != oldWidget.runGoalSignal) {
      _fireTrigger('gimoRunGoalTrigger');
    }
    if (widget.heavyPrSignal != oldWidget.heavyPrSignal) {
      _fireTrigger('gimoHeavyPRTrigger');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    _fireTrigger('gimoFlexTrigger');
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = MediaQuery.disableAnimationsOf(context)
        ? null
        : ref.watch(gymViaRiveBundleProvider).asData?.value;
    _ensureController(bundle);

    final controller = _controller;
    final colors = context.gym;

    Widget content = SizedBox(
      width: widget.size,
      height: widget.size,
      child: controller != null
          ? rive.RiveWidget(
              controller: controller,
              fit: widget.fit,
              keyboardFocus: false,
            )
          : _GimoFallbackAvatar(size: widget.size, colors: colors),
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: content,
      );
    }

    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      child: content,
    );
  }
}

/// Side-profile runner poses authored inside `GimoSideRun` (`0:9700`),
/// mapped 1:1 to `WorkoutVM.sideRunState` (`0:380`).
enum GimoSideRunPose {
  idle(0),
  jog(1),
  sprint(2),
  flex(3);

  const GimoSideRunPose(this.stateValue);
  final int stateValue;
}

/// Reusable animated `GimoSideRun` (`0:9700`) side-profile runner widget.
class GimoSideRunView extends ConsumerStatefulWidget {
  const GimoSideRunView({
    super.key,
    this.pose = GimoSideRunPose.jog,
    this.size = 96,
    this.fit = rive.Fit.contain,
    this.semanticLabel = 'Gimo runner animation',
  });

  final GimoSideRunPose pose;
  final double size;
  final rive.Fit fit;
  final String semanticLabel;

  @override
  ConsumerState<GimoSideRunView> createState() => _GimoSideRunViewState();
}

class _GimoSideRunViewState extends ConsumerState<GimoSideRunView> {
  GymViaRiveBundle? _boundBundle;
  rive.RiveWidgetController? _controller;

  void _ensureController(GymViaRiveBundle? bundle) {
    if (bundle == _boundBundle) return;
    _controller?.dispose();
    _controller = null;
    _boundBundle = bundle;
    if (bundle == null || bundle.isDisposed) return;

    final created = bundle.createController(GymViaArtboards.gimoSideRun);
    if (created == null) return;
    _controller = created;
    _syncPose();
  }

  void _syncPose() {
    _controller?.viewModelInstance?.number('sideRunState')?.value = widget
        .pose
        .stateValue
        .toDouble();
  }

  @override
  void didUpdateWidget(covariant GimoSideRunView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _syncPose();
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
    return Semantics(
      label: widget.semanticLabel,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: controller != null
            ? rive.RiveWidget(
                controller: controller,
                fit: widget.fit,
                keyboardFocus: false,
              )
            : _GimoFallbackAvatar(size: widget.size, colors: context.gym),
      ),
    );
  }
}

class _GimoFallbackAvatar extends StatelessWidget {
  const _GimoFallbackAvatar({required this.size, required this.colors});

  final double size;
  final GymColors colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.accentSoft,
        shape: BoxShape.circle,
        border: Border.all(color: colors.accentHairline, width: 1.4),
      ),
      child: Center(
        child: Icon(
          Icons.fitness_center_rounded,
          size: size * 0.42,
          color: colors.accent,
        ),
      ),
    );
  }
}
