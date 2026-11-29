import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_styles.dart';

class AnimatedGymTrackerBrand extends StatefulWidget {
  const AnimatedGymTrackerBrand({
    required this.logoAsset,
    required this.onLogoTap,
    required this.compact,
    super.key,
  });

  final String logoAsset;
  final VoidCallback onLogoTap;
  final bool compact;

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
  Widget build(BuildContext context) => AnimatedBuilder(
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
              key: const ValueKey('auth-entry-logo'),
              onTap: widget.onLogoTap,
              child: _AnimatedLogo(
                asset: widget.logoAsset,
                compact: widget.compact,
                shinePosition: logoShinePosition,
                shineOpacity: _logoShineOpacity(progress),
              ),
            ),
          ),
          SizedBox(height: widget.compact ? 17 : 26),
          Text(
            'TRAIN · TRACK · TRANSFORM',
            style: GoogleFonts.oswald(
              color: authAccent,
              fontSize: widget.compact ? 10 : 12,
              fontWeight: FontWeight.w700,
              letterSpacing: widget.compact ? 2.6 : 3.3,
            ),
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _AnimatedTitle(
              compact: widget.compact,
              shinePosition: titleShinePosition,
              shineOpacity: _textShineOpacity(progress),
            ),
          ),
        ],
      );
    },
  );
}

class _AnimatedTitle extends StatelessWidget {
  const _AnimatedTitle({
    required this.compact,
    required this.shinePosition,
    required this.shineOpacity,
  });

  final bool compact;
  final double shinePosition;
  final double shineOpacity;

  TextStyle get _style => GoogleFonts.oswald(
    color: authText,
    fontSize: compact ? 43 : 52.8,
    fontWeight: FontWeight.w700,
    height: 1,
    letterSpacing: -1.3,
  );

  Widget _text({required bool shineLayer}) => RichText(
    text: TextSpan(
      style: _style,
      children: [
        TextSpan(
          text: 'GYM',
          style: shineLayer ? const TextStyle(color: Colors.white) : null,
        ),
        TextSpan(
          text: 'TRACKER',
          style: TextStyle(
            color: shineLayer ? Colors.white : authAccent,
            shadows: shineLayer
                ? null
                : [
                    Shadow(
                      color: authAccent.withValues(alpha: .5),
                      blurRadius: 20,
                    ),
                  ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    key: const ValueKey('auth-entry-brand-title'),
    alignment: Alignment.center,
    children: [
      _text(shineLayer: false),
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
          child: _text(shineLayer: true),
        ),
      ),
    ],
  );
}

class _AnimatedLogo extends StatelessWidget {
  const _AnimatedLogo({
    required this.asset,
    required this.compact,
    required this.shinePosition,
    required this.shineOpacity,
  });

  final String asset;
  final bool compact;
  final double shinePosition;
  final double shineOpacity;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 132.0 : 188.0;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: authAccent.withValues(alpha: .055),
        border: Border.all(color: authAccent, width: compact ? 4 : 5),
        boxShadow: [
          BoxShadow(color: authAccent.withValues(alpha: .26), blurRadius: 34),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(compact ? 10 : 14),
            child: Image.asset(
              asset,
              key: const ValueKey('auth-entry-logo-image'),
              fit: BoxFit.contain,
            ),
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
