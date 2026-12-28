import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_typography.dart';
import '../theme/onboarding_palette.dart';
import '../widgets/onboarding_widgets.dart';

/// Friendly, upward-animated entry screen offering a quick start into setup
/// or a one-tap skip straight into the app for the current session.
class WelcomeStepScreen extends StatefulWidget {
  const WelcomeStepScreen({
    required this.firstName,
    required this.scale,
    required this.onStart,
    required this.onSkipToApp,
    super.key,
  });

  final String firstName;
  final double scale;
  final VoidCallback onStart;
  final VoidCallback? onSkipToApp;

  @override
  State<WelcomeStepScreen> createState() => _WelcomeStepScreenState();
}

class _WelcomeStepScreenState extends State<WelcomeStepScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.10),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = widget.scale;
    final name = widget.firstName.trim().isEmpty ? 'there' : widget.firstName;

    return SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24 * s, 28 * s, 24 * s, 24 * s),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0, constraints.maxHeight - 52 * s),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(height: 12 * s),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 104 * s,
                        height: 104 * s,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.card,
                          border: Border.all(
                            color: palette.accent.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: palette.accent.withValues(alpha: 0.22),
                              blurRadius: 34 * s,
                              spreadRadius: 2 * s,
                            ),
                          ],
                        ),
                        padding: EdgeInsets.all(20 * s),
                        child: Image.asset(
                          'assets/images/biceps_logo.webp',
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                      SizedBox(height: 18 * s),
                      Text(
                        'GymVia',
                        style: GymTypography.body(
                          color: palette.accent,
                          fontSize: 14 * s,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1 * s,
                        ),
                      ),
                      SizedBox(height: 14 * s),
                      Text(
                        'Hey $name, let’s make GymVia yours.',
                        textAlign: TextAlign.center,
                        style: GymTypography.body(
                          color: palette.text,
                          fontSize: 30 * s,
                          fontWeight: FontWeight.w800,
                          height: 1.12,
                          letterSpacing: -0.7 * s,
                        ),
                      ),
                      SizedBox(height: 12 * s),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 310 * s),
                        child: Text(
                          'A few quick picks tailor your workouts and AI coach. You can change everything later.',
                          textAlign: TextAlign.center,
                          style: GymTypography.body(
                            color: palette.muted,
                            fontSize: 14 * s,
                            height: 1.48,
                          ),
                        ),
                      ),
                      SizedBox(height: 20 * s),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8 * s,
                        runSpacing: 8 * s,
                        children: [
                          _WelcomeMetaPill(
                            icon: Icons.bolt_rounded,
                            label: 'Under 1 min',
                            scale: s,
                          ),
                          _WelcomeMetaPill(
                            icon: Icons.tune_rounded,
                            label: 'Change anytime',
                            scale: s,
                          ),
                        ],
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 28 * s),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OnboardingPrimaryButton(
                          buttonKey: const ValueKey('onboarding-welcome-start'),
                          label: 'Get started',
                          showArrow: true,
                          onPressed: widget.onStart,
                          scale: s,
                        ),
                        if (widget.onSkipToApp != null) ...[
                          SizedBox(height: 10 * s),
                          OnboardingOutlineButton(
                            buttonKey: const ValueKey(
                              'onboarding-welcome-skip',
                            ),
                            label: 'Continue without setup',
                            onPressed: widget.onSkipToApp,
                            scale: s,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeMetaPill extends StatelessWidget {
  const _WelcomeMetaPill({
    required this.icon,
    required this.label,
    required this.scale,
  });

  final IconData icon;
  final String label;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = OnboardingPalette.of(context);
    final s = scale;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 7 * s),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14 * s, color: palette.accent),
          SizedBox(width: 6 * s),
          Flexible(
            child: Text(
              label,
              style: GymTypography.body(
                color: palette.muted,
                fontSize: 12 * s,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
