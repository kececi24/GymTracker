import 'package:flutter/material.dart';

import '../../../../core/theme/gym_theme.dart';
import '../../../../core/theme/gym_typography.dart';
import '../../../auth/domain/account_session_actions.dart';
import '../../../../shared/widgets/gym_form_field.dart';

class SignOutSheet extends StatelessWidget {
  const SignOutSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final stackedActions = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final cancelButton = OutlinedButton(
      key: const ValueKey('sign-out-sheet-cancel'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.text,
        side: BorderSide(color: colors.hairline),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(false),
      child: Text(
        'CANCEL',
        style: GymTypography.display(
          fontSize: 13,
          color: colors.text,
          letterSpacing: .8,
        ),
      ),
    );
    final confirmButton = FilledButton(
      key: const ValueKey('sign-out-sheet-confirm'),
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: () => Navigator.of(context).pop(true),
      child: Text(
        'SIGN OUT',
        style: GymTypography.display(
          fontSize: 13,
          color: Colors.white,
          letterSpacing: .8,
        ),
      ),
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: .24),
                      ),
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      'SIGN OUT',
                      key: const ValueKey('sign-out-sheet-title'),
                      style: GymTypography.display(
                        fontSize: 18,
                        color: colors.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: colors.hairline),
                ),
                child: Text(
                  'Unsynchronized drafts and queued writes for this account will be deleted.',
                  style: GymTypography.body(
                    fontSize: 12,
                    color: colors.text,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (stackedActions)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cancelButton,
                    const SizedBox(height: 10),
                    confirmButton,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: cancelButton),
                    const SizedBox(width: 10),
                    Expanded(child: confirmButton),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeleteAccountSheet extends StatefulWidget {
  const DeleteAccountSheet({
    super.key,
    required this.requiresPassword,
    required this.onConfirmDelete,
  });

  final bool requiresPassword;
  final Future<AccountDeletionResult> Function({String? password})
  onConfirmDelete;

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.requiresPassword &&
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _deleting = true;
      _error = null;
    });

    final result = await widget.onConfirmDelete(
      password: widget.requiresPassword ? _passwordController.text : null,
    );

    if (!mounted) {
      return;
    }

    if (result.succeeded) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _deleting = false;
      _error = result.cancelled ? null : result.errorMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gym;
    final errorColor = Theme.of(context).colorScheme.error;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: errorColor.withValues(alpha: .24),
                        ),
                      ),
                      child: Icon(
                        Icons.delete_forever_outlined,
                        size: 19,
                        color: errorColor,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        'DELETE ACCOUNT',
                        key: const ValueKey('delete-account-sheet-title'),
                        style: GymTypography.display(
                          fontSize: 18,
                          color: errorColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: colors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'This permanently deletes your profile, avatar, workouts, PRs, programs, schedules, transformation photos, AI coach chats, friends, and login credentials.',
                        style: GymTypography.body(
                          fontSize: 12,
                          color: colors.text,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This action cannot be undone.',
                        style: GymTypography.body(
                          fontSize: 11,
                          color: colors.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.requiresPassword) ...[
                  GymFormField(
                    fieldKey: const ValueKey('delete-account-password-field'),
                    label: 'ENTER YOUR PASSWORD TO CONFIRM',
                    hint: 'Password',
                    icon: Icons.lock_outline,
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!_deleting) {
                        _submit();
                      }
                    },
                    validator: (value) {
                      if ((value ?? '').isEmpty) {
                        return 'Enter your password to confirm deletion.';
                      }
                      return null;
                    },
                    suffix: IconButton(
                      tooltip: _obscurePassword
                          ? 'Show password'
                          : 'Hide password',
                      onPressed: _deleting
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Text(
                    'Verify your Google account to permanently delete your GymVia account.',
                    style: GymTypography.body(
                      fontSize: 12,
                      color: colors.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  Container(
                    key: const ValueKey('delete-account-error-banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: errorColor.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: errorColor.withValues(alpha: .35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, size: 18, color: errorColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: GymTypography.body(
                              fontSize: 12,
                              color: errorColor,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Builder(
                  builder: (context) {
                    final stackedActions =
                        MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                    final cancelButton = OutlinedButton(
                      key: const ValueKey('delete-account-cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.text,
                        side: BorderSide(color: colors.hairline),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _deleting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(
                        'CANCEL',
                        textAlign: TextAlign.center,
                        style: GymTypography.display(
                          fontSize: 13,
                          color: colors.text,
                          letterSpacing: .8,
                        ),
                      ),
                    );
                    final confirmButton = FilledButton(
                      key: const ValueKey('delete-account-confirm'),
                      style: FilledButton.styleFrom(
                        backgroundColor: errorColor,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        elevation: 0,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _deleting ? null : _submit,
                      child: Text(
                        _deleting
                            ? 'DELETING…'
                            : widget.requiresPassword
                            ? 'DELETE ACCOUNT'
                            : 'VERIFY WITH GOOGLE',
                        textAlign: TextAlign.center,
                        style: GymTypography.display(
                          fontSize: 13,
                          color: Colors.white,
                          letterSpacing: .8,
                        ),
                      ),
                    );
                    if (stackedActions) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          cancelButton,
                          const SizedBox(height: 10),
                          confirmButton,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: cancelButton),
                        const SizedBox(width: 10),
                        Expanded(child: confirmButton),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
