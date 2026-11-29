import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'animated_gym_tracker_brand.dart';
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
        const Positioned.fill(
          child: AuthEntryBackground(key: ValueKey('auth-entry-background')),
        ),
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
                          AnimatedGymTrackerBrand(
                            logoAsset: 'assets/images/biceps_logo.webp',
                            onLogoTap: onCreateAccount,
                            compact: compact,
                          ),
                          SizedBox(height: compact ? 14 : 20),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 282),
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
                            constraints: const BoxConstraints(maxWidth: 286),
                            child: SizedBox(
                              width: double.infinity,
                              child: AuthPrimaryButton(
                                key: const ValueKey(
                                  'auth-entry-create-account',
                                ),
                                label: 'Create Account',
                                isBusy: false,
                                onPressed: onCreateAccount,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          TextButton(
                            key: const ValueKey('auth-entry-sign-in'),
                            onPressed: onSignIn,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(250, 48),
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
