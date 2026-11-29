import 'package:flutter/material.dart';

import '../state/auth_state.dart';
import '../validation/auth_validators.dart';
import 'auth_styles.dart';
import 'auth_widgets.dart';

class AuthFormView extends StatelessWidget {
  const AuthFormView({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.authState,
    required this.isRegistering,
    required this.obscurePassword,
    required this.onSubmit,
    required this.onGoogle,
    required this.onToggleMode,
    required this.onTogglePassword,
    required this.onBack,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final AuthState authState;
  final bool isRegistering;
  final bool obscurePassword;
  final VoidCallback onSubmit;
  final VoidCallback onGoogle;
  final VoidCallback onToggleMode;
  final VoidCallback onTogglePassword;
  final VoidCallback onBack;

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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  28,
                  compact ? 16 : 24,
                  28,
                  compact ? 20 : 32,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - (compact ? 36 : 56),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: Form(
                        key: formKey,
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AuthBrandMark(compact: compact),
                              SizedBox(height: compact ? 10 : 23),
                              AuthHeader(
                                isRegistering: isRegistering,
                                compact: compact,
                              ),
                              SizedBox(height: compact ? 15 : 26),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                                child: Column(
                                  children: [
                                    if (isRegistering) ...[
                                      AuthField(
                                        key: const ValueKey(
                                          'auth-display-name',
                                        ),
                                        controller: nameController,
                                        label: 'Display name',
                                        hint: 'How should we call you?',
                                        icon: Icons.person_outline,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.name,
                                        ],
                                        validator: AuthValidators.displayName,
                                      ),
                                      const SizedBox(height: 15),
                                    ],
                                    AuthField(
                                      key: const ValueKey('auth-email'),
                                      controller: emailController,
                                      label: 'Email',
                                      hint: 'you@example.com',
                                      icon: Icons.mail_outline,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autocorrect: false,
                                      autofillHints: const [
                                        AutofillHints.email,
                                      ],
                                      validator: AuthValidators.email,
                                    ),
                                    const SizedBox(height: 15),
                                    AuthField(
                                      key: const ValueKey('auth-password'),
                                      controller: passwordController,
                                      label: 'Password',
                                      hint: isRegistering
                                          ? 'Create a password'
                                          : 'Enter your password',
                                      icon: Icons.lock_outline,
                                      obscureText: obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      autofillHints: [
                                        isRegistering
                                            ? AutofillHints.newPassword
                                            : AutofillHints.password,
                                      ],
                                      onFieldSubmitted: (_) {
                                        if (!authState.isBusy) onSubmit();
                                      },
                                      suffixIcon: IconButton(
                                        tooltip: obscurePassword
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: onTogglePassword,
                                        icon: Icon(
                                          obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                      validator: AuthValidators.password,
                                    ),
                                  ],
                                ),
                              ),
                              if (authState.errorMessage != null) ...[
                                const SizedBox(height: 14),
                                AuthErrorMessage(
                                  message: authState.errorMessage!,
                                ),
                              ],
                              SizedBox(height: compact ? 15 : 23),
                              AuthPrimaryButton(
                                key: const ValueKey('auth-submit'),
                                label: isRegistering
                                    ? 'Create Account'
                                    : 'Sign In',
                                isBusy: authState.isBusy,
                                onPressed: onSubmit,
                              ),
                              const AuthDivider(),
                              AuthGoogleButton(
                                key: const ValueKey('auth-google'),
                                label: isRegistering
                                    ? 'Continue with Google'
                                    : 'Sign in with Google',
                                enabled: !authState.isBusy,
                                onPressed: onGoogle,
                              ),
                              const SizedBox(height: 8),
                              AuthFooterLink(
                                key: const ValueKey('auth-toggle-mode'),
                                prefix: isRegistering
                                    ? 'Already have an account?'
                                    : 'New to GymTracker?',
                                action: isRegistering
                                    ? 'Sign in'
                                    : 'Create account',
                                enabled: !authState.isBusy,
                                onPressed: onToggleMode,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 4,
          right: 10,
          child: IconButton(
            key: const ValueKey('auth-back-to-entry'),
            tooltip: 'Back to welcome',
            onPressed: authState.isBusy ? null : onBack,
            color: authMuted,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ],
    ),
  );
}
