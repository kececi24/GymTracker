import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';

abstract final class BrandShine {
  static const period = Duration(milliseconds: 2500);
  static const delay = Duration(milliseconds: 1500);

  static double position(double progress) =>
      ui.lerpDouble(-2.2, 2.2, (progress / .40).clamp(0.0, 1.0))!;

  static double opacity(double progress) {
    if (progress < .08) return ui.lerpDouble(0, .45, progress / .08)!;
    if (progress < .20) return ui.lerpDouble(.45, 1, (progress - .08) / .12)!;
    if (progress < .32) return ui.lerpDouble(1, .4, (progress - .20) / .12)!;
    if (progress < .40) return ui.lerpDouble(.4, 0, (progress - .32) / .08)!;
    return 0;
  }

  static LinearGradient gradient(double position) => LinearGradient(
    begin: Alignment(position - 1, -.2),
    end: Alignment(position + 1, .2),
    colors: const [
      Colors.transparent,
      Color.fromRGBO(255, 255, 255, .20),
      Colors.white,
      Color.fromRGBO(255, 255, 255, .22),
      Colors.transparent,
    ],
    stops: const [.35, .44, .50, .56, .65],
  );
}

class AnimatedGymTrackerBrand extends StatefulWidget {
  const AnimatedGymTrackerBrand({
    required this.logoAsset,
    this.onLogoTap,
    this.compact = false,
    this.inline = false,
    this.scale = 1.0,
    super.key,
  });

  final String logoAsset;
  final VoidCallback? onLogoTap;
  final bool compact;
  final bool inline;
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
      duration: BrandShine.period,
    );
    _shineDelay = Timer(BrandShine.delay, () {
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
        final titleShinePosition = BrandShine.position(progress);

        final logo = _AnimatedLogo(
          asset: widget.logoAsset,
          shinePosition: logoShinePosition,
          shineOpacity: _logoShineOpacity(progress),
          scale: s,
          compact: widget.compact,
          inline: widget.inline,
        );
        final interactiveLogo = widget.onLogoTap == null
            ? logo
            : Semantics(
                button: true,
                label: 'Create a GymVia account',
                child: GestureDetector(onTap: widget.onLogoTap, child: logo),
              );

        if (widget.inline) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _AnimatedTitle(
                  shinePosition: titleShinePosition,
                  shineOpacity: BrandShine.opacity(progress),
                  scale: s,
                  compact: widget.compact,
                  inline: true,
                ),
                SizedBox(width: 10 * s),
                interactiveLogo,
              ],
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            interactiveLogo,
            SizedBox(height: (widget.compact ? 14 : 26) * s),
            if (!widget.compact) ...[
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
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _AnimatedTitle(
                shinePosition: titleShinePosition,
                shineOpacity: BrandShine.opacity(progress),
                scale: s,
                compact: widget.compact,
                inline: false,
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
    required this.compact,
    this.inline = false,
  });

  final double shinePosition;
  final double shineOpacity;
  final double scale;
  final bool compact;
  final bool inline;

  TextStyle _style(BuildContext context) => TextStyle(
    fontFamily: 'Oswald',
    color: (compact || inline) ? context.gym.accent : context.gym.text,
    fontSize: (inline ? 28 : (compact ? 13 : 52.8)) * scale,
    fontWeight: FontWeight.w700,
    height: inline ? 1 : (compact ? null : 1),
    letterSpacing: (inline ? 1.0 : (compact ? 2.9 : -1.3)) * scale,
  );

  Widget _text(BuildContext context, {required bool shineLayer}) => RichText(
    text: TextSpan(
      style: _style(context),
      children: (compact || inline)
          ? [
              TextSpan(
                text: 'GymVia',
                style: shineLayer ? const TextStyle(color: Colors.white) : null,
              ),
            ]
          : [
              TextSpan(
                text: 'GYM',
                style: shineLayer ? const TextStyle(color: Colors.white) : null,
              ),
              TextSpan(
                text: 'VIA',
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
          shaderCallback: (bounds) =>
              BrandShine.gradient(shinePosition).createShader(bounds),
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
    required this.compact,
    this.inline = false,
  });

  final String asset;
  final double shinePosition;
  final double shineOpacity;
  final double scale;
  final bool compact;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final size = (inline ? 52 : (compact ? 86 : 188)) * scale;
    final useCompactStyle = compact || inline;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.gym.accent.withValues(
          alpha: useCompactStyle ? .08 : .055,
        ),
        border: Border.all(
          color: context.gym.accent.withValues(
            alpha: useCompactStyle ? .75 : 1,
          ),
          width: (inline ? 1.75 : (compact ? 2 : 5)) * scale,
        ),
        boxShadow: [
          BoxShadow(
            color: context.gym.accent.withValues(
              alpha: useCompactStyle ? .2 : .26,
            ),
            blurRadius: (inline ? 16 : (compact ? 26 : 34)) * scale,
            offset: inline
                ? Offset(0, 5 * scale)
                : (compact ? Offset(0, 10 * scale) : Offset.zero),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all((inline ? 6 : (compact ? 10 : 14)) * scale),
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
