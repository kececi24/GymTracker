import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import 'auth_screen.dart';
import 'widgets/animated_gym_tracker_brand.dart';

enum _AuthEntryStep { entry, signIn, register }

class AuthEntryFlow extends StatefulWidget {
  const AuthEntryFlow({super.key});

  @override
  State<AuthEntryFlow> createState() => _AuthEntryFlowState();
}

class _AuthEntryFlowState extends State<AuthEntryFlow> {
  _AuthEntryStep _step = _AuthEntryStep.entry;

  void _open(_AuthEntryStep next) => setState(() => _step = next);

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: switch (_step) {
        _AuthEntryStep.entry => EntryScreen(
          key: const ValueKey('entry'),
          onCreateAccount: () => _open(_AuthEntryStep.register),
          onSignIn: () => _open(_AuthEntryStep.signIn),
        ),
        _AuthEntryStep.signIn => AuthScreen(
          key: const ValueKey('auth-sign-in'),
          initialRegistering: false,
          onBackToEntry: () => _open(_AuthEntryStep.entry),
        ),
        _AuthEntryStep.register => AuthScreen(
          key: const ValueKey('auth-register'),
          initialRegistering: true,
          onBackToEntry: () => _open(_AuthEntryStep.entry),
        ),
      },
    );
  }
}

class EntryScreen extends StatelessWidget {
  const EntryScreen({
    required this.onCreateAccount,
    required this.onSignIn,
    super.key,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return Scaffold(
      key: const ValueKey('entry-screen'),
      backgroundColor: colors.background,
      body: _EntryBackdrop(
        scale: s,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 24 * s),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 44 * s),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedGymTrackerBrand(
                          logoAsset: 'assets/images/biceps_logo.webp',
                          onLogoTap: onCreateAccount,
                          scale: s,
                        ),
                        SizedBox(height: 15 * s),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 282 * s),
                          child: Text(
                            'Build your plan, track every rep, and turn consistent effort into visible progress.',
                            textAlign: TextAlign.center,
                            style: GymTypography.body(
                              color: colors.muted,
                              fontSize: 14 * s,
                              height: 1.6,
                            ),
                          ),
                        ),
                        SizedBox(height: 27 * s),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 286 * s),
                          child: SizedBox(
                            width: double.infinity,
                            height: 52 * s,
                            child: FilledButton(
                              key: const ValueKey('entry-create-account'),
                              onPressed: onCreateAccount,
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.accent,
                                disabledBackgroundColor: colors.accent
                                    .withValues(alpha: .25),
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                                elevation: 0,
                                shadowColor: colors.accent,
                              ),
                              child: Text(
                                'CREATE ACCOUNT',
                                style: GymTypography.display(
                                  color: Colors.white,
                                  fontSize: 15 * s,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: .85 * s,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 5 * s),
                        TextButton(
                          key: const ValueKey('entry-sign-in'),
                          onPressed: onSignIn,
                          style: TextButton.styleFrom(
                            minimumSize: Size(250 * s, 48 * s),
                            foregroundColor: colors.text,
                          ),
                          child: Text(
                            'Already have an account? Sign in',
                            style:
                                GymTypography.body(
                                  fontSize: 14 * s,
                                  color: colors.text,
                                ).copyWith(
                                  decoration: TextDecoration.underline,
                                  decorationColor: colors.text,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryBackdrop extends StatelessWidget {
  const _EntryBackdrop({required this.scale, required this.child});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.heroStart, colors.heroEnd],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: -90 * scale,
            right: -30 * scale,
            bottom: -170 * scale,
            height: 420 * scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    colors.accent.withValues(alpha: .23),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _EntryGridPainter(colors.accent, scale),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _EntryGridPainter extends CustomPainter {
  const _EntryGridPainter(this.color, this.scale);

  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .035)
      ..strokeWidth = 1;
    final step = math.max(24.0, 38.0 * scale);
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _EntryGridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.scale != scale;
}
