class Validators {
  Validators._();

  static String? fullName(String? value) {
    final String text = value == null ? '' : value.trim();
    if (text.isEmpty) {
      return 'Please enter your full name.';
    }
    if (text.length < 2) {
      return 'Your name is a little too short.';
    }
    return null;
  }

  static String? email(String? value) {
    final String text = value == null ? '' : value.trim();
    if (text.isEmpty) {
      return 'Please enter your email address.';
    }
    final RegExp pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!pattern.hasMatch(text)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final String text = value ?? '';
    if (text.isEmpty) {
      return 'Please enter your password.';
    }
    if (text.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    if (text.length > 72) {
      return 'Password must be 72 characters or fewer.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    final String text = value ?? '';
    if (text.isEmpty) {
      return 'Please confirm your password.';
    }
    if (text != password) {
      return 'Those passwords do not match.';
    }
    return null;
  }
}
