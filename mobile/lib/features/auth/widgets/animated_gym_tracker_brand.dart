import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/gym_theme.dart';

class AnimatedGymTrackerBrand extends StatefulWidget {
  const AnimatedGymTrackerBrand({
    required this.logoAsset,
    required this.onLogoTap,
    this.scale = 1.0,
    super.key,
  });

  final String logoAsset;
  final VoidCallback onLogoTap;
  final double scale;

  @override
  State<AnimatedGymTrackerBrand> createState() =>
      _AnimatedGymTrackerBrandState();
}

class _AnimatedGymTrackerBrandState extends State<AnimatedGymTrackerBrand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;
  Timer? _shineDelay;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _shineDelay = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) _shineController.repeat();
    });
  }

  @override
  void dispose() {
    _shineDelay?.cancel();
    _shineController.dispose();
    super.dispose();
  }

  double _mix(double start, double end, double value) =>
      ui.lerpDouble(start, end, value)!;

  double _textShineOpacity(double progress) {
    if (progress < .08) return _mix(0, .45, progress / .08);
    if (progress < .20) return _mix(.45, 1, (progress - .08) / .12);
    if (progress < .32) return _mix(1, .4, (progress - .20) / .12);
    if (progress < .40) return _mix(.4, 0, (progress - .32) / .08);
    return 0;
  }

  double _logoShineOpacity(double progress) {
    if (progress < .10) return _mix(0, .18, progress / .10);
    if (progress < .20) return _mix(.18, .72, (progress - .10) / .10);
    if (progress < .31) return _mix(.72, .16, (progress - .20) / .11);
    if (progress < .40) return _mix(.16, 0, (progress - .31) / .09);
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    return AnimatedBuilder(
      animation: _shineController,
      builder: (context, _) {
        final progress = _shineController.value;
        final sweepProgress = (progress / .40).clamp(0.0, 1.0);
        final logoShinePosition = _mix(2.2, -2.2, sweepProgress);
        final titleShinePosition = _mix(-2.2, 2.2, sweepProgress);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: 'Create a GymTracker account',
              child: GestureDetector(
                onTap: widget.onLogoTap,
                child: _AnimatedLogo(
                  asset: widget.logoAsset,
                  shinePosition: logoShinePosition,
                  shineOpacity: _logoShineOpacity(progress),
                  scale: s,
                ),
              ),
            ),
            SizedBox(height: 26 * s),
            Text(
              'TRAIN · TRACK · TRANSFORM',
              style: TextStyle(
                fontFamily: 'Oswald',
                color: context.gym.accent,
                fontSize: 12 * s,
                fontWeight: FontWeight.w700,
                letterSpacing: 3.3 * s,
              ),
            ),
            SizedBox(height: 7 * s),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _AnimatedTitle(
                shinePosition: titleShinePosition,
                shineOpacity: _textShineOpacity(progress),
                scale: s,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AnimatedTitle extends StatelessWidget {
  const _AnimatedTitle({
    required this.shinePosition,
    required this.shineOpacity,
    required this.scale,
  });

  final double shinePosition;
  final double shineOpacity;
  final double scale;

  TextStyle _style(BuildContext context) => TextStyle(
    fontFamily: 'Oswald',
    color: context.gym.text,
    fontSize: 52.8 * scale,
    fontWeight: FontWeight.w700,
    height: 1,
    letterSpacing: -1.3 * scale,
  );

  Widget _text(BuildContext context, {required bool shineLayer}) => RichText(
    text: TextSpan(
      style: _style(context),
      children: [
        TextSpan(
          text: 'GYM',
          style: shineLayer ? const TextStyle(color: Colors.white) : null,
        ),
        TextSpan(
          text: 'TRACKER',
          style: TextStyle(
            color: shineLayer ? Colors.white : context.gym.accent,
            shadows: shineLayer
                ? null
                : [
                    Shadow(
                      color: context.gym.accent.withValues(alpha: .5),
                      blurRadius: 20 * scale,
                    ),
                  ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      _text(context, shineLayer: false),
      Opacity(
        opacity: shineOpacity,
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(shinePosition - 1, -.2),
            end: Alignment(shinePosition + 1, .2),
            colors: const [
              Colors.transparent,
              Color.fromRGBO(255, 255, 255, .20),
              Colors.white,
              Color.fromRGBO(255, 255, 255, .22),
              Colors.transparent,
            ],
            stops: const [.35, .44, .50, .56, .65],
          ).createShader(bounds),
          child: _text(context, shineLayer: true),
        ),
      ),
    ],
  );
}

class _AnimatedLogo extends StatelessWidget {
  const _AnimatedLogo({
    required this.asset,
    required this.shinePosition,
    required this.shineOpacity,
    required this.scale,
  });

  final String asset;
  final double shinePosition;
  final double shineOpacity;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = 188 * scale;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.gym.accent.withValues(alpha: .055),
        border: Border.all(color: context.gym.accent, width: 5 * scale),
        boxShadow: [
          BoxShadow(
            color: context.gym.accent.withValues(alpha: .26),
            blurRadius: 34 * scale,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(14 * scale),
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
          Opacity(
            opacity: shineOpacity,
            child: Transform.translate(
              offset: Offset(shinePosition * size, 0),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(0, 1, math.tan(-14 * math.pi / 180)),
                child: Center(
                  child: Container(
                    width: size * .30,
                    height: size * 1.25,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Color.fromRGBO(255, 255, 255, .72),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
