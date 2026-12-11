import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gym_theme.dart';
import '../../core/theme/gym_typography.dart';
import 'auth_controller.dart';
import 'auth_repository.dart';
import 'widgets/auth_widgets.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    this.initialRegistering = false,
    this.onBackToEntry,
    super.key,
  });

  final bool initialRegistering;
  final VoidCallback? onBackToEntry;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late bool _isRegistering = widget.initialRegistering;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() {
      _isRegistering = !_isRegistering;
      _formKey.currentState?.reset();
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    final controller = ref.read(authControllerProvider.notifier);

    if (_isRegistering) {
      await controller.register(
        displayName: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      await controller.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }

  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    await ref.read(authControllerProvider.notifier).signInWithGoogle();
  }

  Future<void> _showForgotPasswordSheet(BuildContext context) async {
    final colors = context.gym;
    final colorScheme = Theme.of(context).colorScheme;
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final resetFormKey = GlobalKey<FormState>();
    var isSending = false;
    String? feedbackMessage;
    var isError = false;
    var sent = false;

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: colors.background,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Future<void> submitReset() async {
              if (!(resetFormKey.currentState?.validate() ?? false) ||
                  isSending) {
                return;
              }
              setSheetState(() {
                isSending = true;
                feedbackMessage = null;
                isError = false;
              });
              final targetEmail = resetEmailController.text.trim();
              try {
                await ref
                    .read(authControllerProvider.notifier)
                    .sendPasswordResetEmail(email: targetEmail);
                if (!sheetContext.mounted) return;
                setSheetState(() {
                  isSending = false;
                  sent = true;
                  isError = false;
                  feedbackMessage =
                      'If an account exists for $targetEmail, a password reset link has been sent. Check your inbox.';
                });
              } on AuthFailure catch (error) {
                if (!sheetContext.mounted) return;
                setSheetState(() {
                  isSending = false;
                  isError = true;
                  feedbackMessage = error.message;
                });
              } catch (_) {
                if (!sheetContext.mounted) return;
                setSheetState(() {
                  isSending = false;
                  isError = true;
                  feedbackMessage =
                      'Could not send password reset email. Please try again.';
                });
              }
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Form(
                  key: resetFormKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock_reset_outlined, color: colors.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'RESET PASSWORD',
                              style: GymTypography.display(
                                fontSize: 20,
                                color: colors.text,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: Icon(Icons.close, color: colors.muted),
                            tooltip: 'Close',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter your account email and we will send you a link to choose a new password.',
                        style: GymTypography.body(
                          color: colors.muted,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AuthField(
                        fieldKey: const ValueKey('forgot-password-email'),
                        label: 'Email',
                        hint: 'you@example.com',
                        icon: Icons.mail_outline,
                        controller: resetEmailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.email],
                        onFieldSubmitted: (_) => submitReset(),
                        validator: _validateEmail,
                      ),
                      if (feedbackMessage != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          key: const ValueKey('forgot-password-feedback'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: (isError ? colorScheme.error : colors.green)
                                .withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  (isError ? colorScheme.error : colors.green)
                                      .withValues(alpha: .35),
                            ),
                          ),
                          child: Text(
                            feedbackMessage!,
                            style: GymTypography.body(
                              color: isError ? colorScheme.error : colors.text,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      AuthPrimaryButton(
                        buttonKey: const ValueKey('forgot-password-submit'),
                        label: sent ? 'Done' : 'Send reset link',
                        isLoading: isSending,
                        onPressed: sent
                            ? () => Navigator.pop(sheetContext)
                            : submitReset,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      resetEmailController.dispose();
    }
  }

  String? _validateName(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Enter a display name.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) {
      return 'Enter your email address.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Enter your password.';
    }
    if (password.length < 6) {
      return 'Use at least 6 characters.';
    }
    return null;
  }

  Future<void> _showPrivacyPolicySheet(BuildContext context) async {
    final colors = context.gym;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.background,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.verified_user_outlined, color: colors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'PRIVACY POLICY & TERMS',
                        style: GymTypography.display(
                          fontSize: 20,
                          color: colors.text,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: Icon(Icons.close, color: colors.muted),
                      tooltip: 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _policyItem(
                  colors,
                  'Private by default',
                  'Your profile, goals, workouts, and progress metrics are scoped strictly to your Firebase account.',
                ),
                _policyItem(
                  colors,
                  'No third-party ad tracking',
                  'GymTracker does not sell your training data or track you across third-party apps.',
                ),
                _policyItem(
                  colors,
                  'Explicit sharing control',
                  'Friend requests and workout summary shares are opt-in and revocable anytime from Profile > Privacy.',
                ),
                _policyItem(
                  colors,
                  'Local data & sign-out',
                  'Offline drafts stay scoped to your account on this device and are cleared upon confirmed sign-out.',
                ),
                _policyItem(
                  colors,
                  'Not medical advice',
                  'GymTracker is a fitness planning tool for users aged 16+ and does not provide medical or clinical advice.',
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('GOT IT'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _policyItem(GymColors colors, String heading, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: GymTypography.body(
            color: colors.text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          body,
          style: GymTypography.body(
            color: colors.muted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final colorScheme = Theme.of(context).colorScheme;
    final authState = ref.watch(authControllerProvider);
    final hostSize = MediaQuery.sizeOf(context);
    final frameWidth = math.min(hostSize.width, 520.0);
    final frameHeight = math.min(hostSize.height, 980.0);
    final s = math
        .min(frameWidth / 390.0, frameHeight / 844.0)
        .clamp(0.75, 1.15);

    return Scaffold(
      key: const ValueKey('auth-screen'),
      backgroundColor: colors.background,
      body: AuthBackdrop(
        scale: s,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(28 * s, 20 * s, 28 * s, 28 * s),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 48 * s),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Form(
                      key: _formKey,
                      child: AutofillGroup(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _BrandHeader(
                              scale: s,
                              onBackToEntry: widget.onBackToEntry,
                              isBusy: authState.isBusy,
                            ),
                            SizedBox(height: 22 * s),
                            Text(
                              _isRegistering
                                  ? 'Create your account'
                                  : 'Welcome back',
                              style: GymTypography.display(
                                color: colors.text,
                                fontSize: 34 * s,
                                fontWeight: FontWeight.w700,
                                height: 1.05,
                                letterSpacing: -.7 * s,
                              ),
                            ),
                            SizedBox(height: 8 * s),
                            Text(
                              _isRegistering
                                  ? 'Set up your private training space.'
                                  : 'Sign in to continue your training.',
                              style: GymTypography.body(
                                color: colors.muted,
                                fontSize: 14 * s,
                                height: 1.55,
                              ),
                            ),
                            SizedBox(height: 20 * s),
                            if (_isRegistering) ...[
                              AuthField(
                                fieldKey: const ValueKey('auth-display-name'),
                                label: 'Display name',
                                hint: 'Your name',
                                icon: Icons.person_outline,
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                validator: _validateName,
                                scale: s,
                              ),
                              SizedBox(height: 15 * s),
                            ],
                            AuthField(
                              fieldKey: const ValueKey('auth-email'),
                              label: 'Email',
                              hint: 'you@example.com',
                              icon: Icons.mail_outline,
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.email],
                              validator: _validateEmail,
                              scale: s,
                            ),
                            SizedBox(height: 15 * s),
                            AuthField(
                              fieldKey: const ValueKey('auth-password'),
                              label: 'Password',
                              hint: _isRegistering
                                  ? 'Create a password'
                                  : 'Enter your password',
                              icon: Icons.lock_outline,
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: [
                                _isRegistering
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              onFieldSubmitted: (_) {
                                if (!authState.isBusy) {
                                  _submit();
                                }
                              },
                              validator: _validatePassword,
                              scale: s,
                              suffix: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            if (!_isRegistering) ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  key: const ValueKey('auth-forgot-password'),
                                  onPressed: authState.isBusy
                                      ? null
                                      : () => _showForgotPasswordSheet(context),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 44),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4 * s,
                                      vertical: 6 * s,
                                    ),
                                  ),
                                  child: Text(
                                    'Forgot password?',
                                    style: GymTypography.body(
                                      color: colors.accent,
                                      fontSize: 12.5 * s,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (authState.errorMessage != null) ...[
                              SizedBox(height: 14 * s),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14 * s,
                                  vertical: 12 * s,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.error.withValues(
                                    alpha: .1,
                                  ),
                                  borderRadius: BorderRadius.circular(14 * s),
                                  border: Border.all(
                                    color: colorScheme.error.withValues(
                                      alpha: .35,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 18 * s,
                                      color: colorScheme.error,
                                    ),
                                    SizedBox(width: 8 * s),
                                    Expanded(
                                      child: Text(
                                        authState.errorMessage!,
                                        style: GymTypography.body(
                                          color: colorScheme.error,
                                          fontSize: 12.5 * s,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(height: 20 * s),
                            AuthPrimaryButton(
                              buttonKey: const ValueKey('auth-submit'),
                              label: _isRegistering
                                  ? 'Create account'
                                  : 'Sign in',
                              isLoading: authState.isBusy,
                              onPressed: authState.isBusy ? null : _submit,
                              scale: s,
                            ),
                            if (_isRegistering) ...[
                              SizedBox(height: 10 * s),
                              Center(
                                child: TextButton(
                                  key: const ValueKey('auth-privacy-notice'),
                                  onPressed: () =>
                                      _showPrivacyPolicySheet(context),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8 * s,
                                      vertical: 6 * s,
                                    ),
                                  ),
                                  child: Text.rich(
                                    TextSpan(
                                      text:
                                          'By creating an account, you agree to GymTracker\'s ',
                                      style: GymTypography.body(
                                        color: colors.muted,
                                        fontSize: 11.5 * s,
                                        height: 1.4,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: 'Privacy Policy & Terms',
                                          style: GymTypography.body(
                                            color: colors.accent,
                                            fontSize: 11.5 * s,
                                            fontWeight: FontWeight.w700,
                                            height: 1.4,
                                          ),
                                        ),
                                        const TextSpan(text: '.'),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                            AuthDivider(label: 'or', scale: s),
                            AuthSecondaryButton.google(
                              buttonKey: const ValueKey('auth-google'),
                              label: 'Continue with Google',
                              onPressed: authState.isBusy
                                  ? null
                                  : _signInWithGoogle,
                              scale: s,
                            ),
                            SizedBox(height: 8 * s),
                            AuthFooterLink(
                              buttonKey: const ValueKey('auth-toggle-mode'),
                              prefix: _isRegistering
                                  ? 'Already have an account?'
                                  : 'New to GymTracker?',
                              action: _isRegistering
                                  ? 'Sign in'
                                  : 'Create account',
                              onPressed: authState.isBusy ? null : _toggleMode,
                              scale: s,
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
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.scale,
    required this.isBusy,
    this.onBackToEntry,
  });

  final double scale;
  final bool isBusy;
  final VoidCallback? onBackToEntry;

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            if (onBackToEntry != null)
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  key: const ValueKey('auth-back-to-entry'),
                  onPressed: isBusy ? null : onBackToEntry,
                  tooltip: 'Back',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.card,
                    foregroundColor: colors.text,
                    disabledForegroundColor: colors.muted,
                    side: BorderSide(color: colors.hairline),
                    fixedSize: Size.square(40 * scale),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(Icons.chevron_left, size: 22 * scale),
                ),
              ),
            AuthBrandMark(scale: scale),
          ],
        ),
        SizedBox(height: 14 * scale),
        Text(
          'GymTracker',
          style: GymTypography.display(
            color: colors.accent,
            fontSize: 13 * scale,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.9 * scale,
          ),
        ),
        SizedBox(height: 4 * scale),
        Text(
          'Plan, log, and review your training.',
          textAlign: TextAlign.center,
          style: GymTypography.body(
            color: colors.muted,
            fontSize: 13 * scale,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
