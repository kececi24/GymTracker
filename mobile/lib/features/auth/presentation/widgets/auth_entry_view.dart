import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_styles.dart';
import 'auth_widgets.dart';

class AuthEntryView extends StatelessWidget {
  const AuthEntryView({
    required this.onCreateAccount,
    required this.onSignIn,
    super.key,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('auth-screen'),
    backgroundColor: authPage,
    body: Stack(
      children: [
        const Positioned.fill(child: AuthBackground()),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 700;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  28,
                  compact ? 18 : 28,
                  28,
                  compact ? 20 : 30,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - (compact ? 38 : 58),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _EntryBrand(compact: compact),
                          SizedBox(height: compact ? 14 : 20),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 315),
                            child: Text(
                              'Build your plan, track every rep, and turn consistent effort into visible progress.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                color: authMuted,
                                fontSize: compact ? 12 : 14,
                                height: 1.6,
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 20 : 28),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 310),
                            child: AuthPrimaryButton(
                              key: const ValueKey('auth-entry-create-account'),
                              label: 'Create Account',
                              isBusy: false,
                              onPressed: onCreateAccount,
                            ),
                          ),
                          const SizedBox(height: 5),
                          TextButton(
                            key: const ValueKey('auth-entry-sign-in'),
                            onPressed: onSignIn,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(280, 48),
                              foregroundColor: authText,
                            ),
                            child: Text(
                              'Already have an account? Sign in',
                              style: GoogleFonts.inter(
                                color: authText,
                                fontSize: 14,
                                decoration: TextDecoration.underline,
                                decorationColor: authText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _EntryBrand extends StatelessWidget {
  const _EntryBrand({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final logoSize = compact ? 132.0 : 174.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: authAccent.withValues(alpha: .055),
            border: Border.all(color: authAccent, width: compact ? 4 : 5),
            boxShadow: [
              BoxShadow(
                color: authAccent.withValues(alpha: .26),
                blurRadius: 34,
              ),
            ],
          ),
          child: Icon(
            Icons.fitness_center_rounded,
            color: authAccent,
            size: compact ? 62 : 82,
          ),
        ),
        SizedBox(height: compact ? 17 : 26),
        Text(
          'TRAIN · TRACK · TRANSFORM',
          style: GoogleFonts.oswald(
            color: authAccent,
            fontSize: compact ? 10 : 12,
            fontWeight: FontWeight.w700,
            letterSpacing: compact ? 2.6 : 3.3,
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'GYM'),
                TextSpan(
                  text: 'TRACKER',
                  style: TextStyle(
                    color: authAccent,
                    shadows: [
                      Shadow(
                        color: authAccent.withValues(alpha: .5),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            style: GoogleFonts.oswald(
              color: authText,
              fontSize: compact ? 43 : 53,
              fontWeight: FontWeight.w700,
              height: 1,
              letterSpacing: -1.3,
            ),
          ),
        ),
      ],
    );
  }
}
