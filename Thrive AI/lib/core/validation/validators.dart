/// Pure, reusable input validators. Each returns a user-friendly error message
/// for invalid input, or `null` when the value is acceptable. No UI, no state —
/// safe to use from `TextFormField.validator` or manual on-submit checks.
abstract final class Validators {
  static final RegExp _emailRe = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$",
  );
  static final RegExp _nameRe = RegExp(r"^[\p{L}][\p{L} .'-]*$", unicode: true);
  static final RegExp _digitsRe = RegExp(r'^\d+$');
  static final RegExp _phoneRe = RegExp(r'^\+?[0-9 ()-]{7,18}$');

  /// Generic non-empty check. [field] names the field in the message.
  static String? requiredField(String? value, {String field = 'This field'}) {
    if (value == null || value.trim().isEmpty) return '$field is required';
    return null;
  }

  static String? name(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Name is required';
    if (v.length < 2) return 'Please enter your full name';
    if (!_nameRe.hasMatch(v)) return 'Name contains invalid characters';
    return null;
  }

  static String? email(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Email is required';
    if (!_emailRe.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  /// Password rule for account creation / reset (not for sign-in).
  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!v.contains(RegExp(r'[A-Za-z]')) || !v.contains(RegExp(r'\d'))) {
      return 'Include both letters and numbers';
    }
    return null;
  }

  /// Light check for the sign-in field (don't reveal policy on login).
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Please re-enter your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? otpCode(String? value, {int length = 6}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter the verification code';
    if (!_digitsRe.hasMatch(v)) return 'Code must be digits only';
    if (v.length != length) return 'Enter all $length digits';
    return null;
  }

  /// Age is optional (used for personalization). Validate only if provided.
  static String? ageOptional(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    if (!_digitsRe.hasMatch(v)) return 'Age must be a number';
    final n = int.tryParse(v);
    if (n == null || n < 13 || n > 120) return 'Enter a valid age (13–120)';
    return null;
  }

  /// Phone is optional in profile. Validate only if provided.
  static String? phoneOptional(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    if (!_phoneRe.hasMatch(v)) return 'Enter a valid phone number';
    return null;
  }
}
