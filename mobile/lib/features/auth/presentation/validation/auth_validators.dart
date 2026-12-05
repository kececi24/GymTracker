abstract final class AuthValidators {
  static String? displayName(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Enter a display name.';
    return null;
  }

  static String? email(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password.';
    if (password.length < 6) return 'Use at least 6 characters.';
    return null;
  }
}
