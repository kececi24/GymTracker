import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/auth_controller.dart';
import '../widgets/auth_entry_view.dart';
import '../widgets/auth_form_view.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _showEntry = true;
  bool _isRegistering = false;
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
      _obscurePassword = true;
      _formKey.currentState?.reset();
    });
  }

  void _openAuth({required bool registering}) {
    setState(() {
      _showEntry = false;
      _isRegistering = registering;
      _obscurePassword = true;
      _formKey.currentState?.reset();
    });
  }

  void _openEntry() {
    FocusScope.of(context).unfocus();
    setState(() => _showEntry = true);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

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

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    if (_showEntry) {
      return AuthEntryView(
        onCreateAccount: () => _openAuth(registering: true),
        onSignIn: () => _openAuth(registering: false),
      );
    }

    return AuthFormView(
      formKey: _formKey,
      nameController: _nameController,
      emailController: _emailController,
      passwordController: _passwordController,
      authState: authState,
      isRegistering: _isRegistering,
      obscurePassword: _obscurePassword,
      onSubmit: _submit,
      onGoogle: _signInWithGoogle,
      onToggleMode: _toggleMode,
      onTogglePassword: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      onBack: _openEntry,
    );
  }
}
