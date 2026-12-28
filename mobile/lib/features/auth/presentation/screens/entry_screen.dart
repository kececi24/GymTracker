import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import 'auth_screen.dart';
import '../widgets/animated_gym_tracker_brand.dart';
import '../../../../shared/widgets/gym_primary_button.dart';
import '../../../../shared/widgets/gym_hero_backdrop.dart';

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
      body: GymHeroBackdrop.auth(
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
                            'Build your dream physique. Track your progress. Get results faster.',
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
                          child: _CreateAccountShine(
                            child: GymPrimaryButton(
                              buttonKey: const ValueKey('entry-create-account'),
                              label: 'CREATE ACCOUNT',
                              onPressed: onCreateAccount,
                              scale: s,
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

class _CreateAccountShine extends StatefulWidget {
  const _CreateAccountShine({required this.child});

  final Widget child;

  @override
  State<_CreateAccountShine> createState() => _CreateAccountShineState();
}

class _CreateAccountShineState extends State<_CreateAccountShine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Timer _delay;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: BrandShine.period * 2,
    );
    _delay = Timer(BrandShine.delay, () => _controller.repeat());
  }

  @override
  void dispose() {
    _delay.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final progress = _controller.value;
                return Opacity(
                  opacity: BrandShine.opacity(progress) * .35,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      gradient: BrandShine.gradient(
                        BrandShine.position(progress),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
