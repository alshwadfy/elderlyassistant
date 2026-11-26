import 'arabic_digits.dart';

/// Input validation rules for phone numbers (v4), OTP codes, emails, and forms.
///
/// Normalizes Eastern Arabic digits (`٠١٢٣٤٥٦٧٨٩`) automatically so elders typing
/// with an Arabic keypad never hit false validation rejections.
class Validators {
  const Validators._();

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _sixDigitPattern = RegExp(r'^\d{6}$');

  /// Normalizes Arabic-Indic digits (`٠-٩`) to ASCII (`0-9`) and strips spaces/hyphens.
  static String normalizePhoneDigits(String raw) {
    final ascii = ArabicDigits.toWesternDigits(raw.trim());
    return ascii.replaceAll(RegExp(r'[\s\-()]'), '');
  }

  /// Accepts Egyptian mobile/landline (`01XXXXXXXXX`, `+201XXXXXXXXX`, `02XXXXXXXX`)
  /// and standard E.164 international phone numbers (9 to 15 digits).
  static bool isValidPhone(String value) {
    final cleaned = normalizePhoneDigits(value);
    if (cleaned.isEmpty) return false;
    return RegExp(r'^\+?\d{9,15}$').hasMatch(cleaned);
  }

  static String maskPhoneForDisplay(String raw) {
    final ascii = ArabicDigits.toWesternDigits(raw.trim());
    final digitsOnly = ascii.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length < 7) return raw.trim();
    final suffix = digitsOnly.substring(digitsOnly.length - 4);
    if (digitsOnly.startsWith('20') && digitsOnly.length >= 11) {
      final prefix = digitsOnly.substring(2, 5);
      return '+20 $prefix ••• $suffix';
    }
    if (digitsOnly.startsWith('0') && digitsOnly.length >= 10) {
      final prefix = digitsOnly.substring(1, 4);
      return '+20 $prefix ••• $suffix';
    }
    final head = digitsOnly.substring(0, 3);
    return '+$head ••• $suffix';
  }

  static bool isValidEmail(String value) =>
      _emailPattern.hasMatch(value.trim());

  static bool isValidPassword(String value, {int minLength = 8}) =>
      value.trim().length >= minLength;

  static bool isValidSixDigitCode(String value) {
    final ascii = ArabicDigits.toWesternDigits(
      value.trim(),
    ).replaceAll(RegExp(r'\s+'), '');
    return _sixDigitPattern.hasMatch(ascii);
  }

  static String? requiredField(String? value, {required String errorMessage}) {
    if (value == null || value.trim().isEmpty) {
      return errorMessage;
    }
    return null;
  }

  static String? phone(
    String? value, {
    required String requiredMsg,
    required String invalidMsg,
  }) {
    if (value == null || value.trim().isEmpty) return requiredMsg;
    if (!isValidPhone(value)) return invalidMsg;
    return null;
  }

  static String? email(
    String? value, {
    required String requiredMsg,
    required String invalidMsg,
  }) {
    if (value == null || value.trim().isEmpty) return requiredMsg;
    if (!isValidEmail(value)) return invalidMsg;
    return null;
  }

  static String? password(
    String? value, {
    int minLength = 8,
    required String requiredMsg,
    required String tooShortMsg,
  }) {
    if (value == null || value.trim().isEmpty) return requiredMsg;
    if (!isValidPassword(value, minLength: minLength)) return tooShortMsg;
    return null;
  }
}
