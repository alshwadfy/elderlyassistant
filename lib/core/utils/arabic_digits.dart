/// Single source of truth for locale-aware numerals (`٠١٢٣٤٥٦٧٨٩` vs `0123456789`).
class ArabicDigits {
  const ArabicDigits._();

  static const List<String> _western = [
    '0',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
  ];

  static const List<String> _eastern = [
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  /// Formats any integer/string value using Arabic-Indic numerals in Arabic or
  /// Western digits in English. Normalizes any pre-existing Arabic digits in `en`.
  static String format(Object input, {bool useArabic = true}) {
    var out = input.toString();
    if (useArabic) {
      for (var i = 0; i < _western.length; i++) {
        out = out.replaceAll(_western[i], _eastern[i]);
      }
    } else {
      for (var i = 0; i < _eastern.length; i++) {
        out = out.replaceAll(_eastern[i], _western[i]);
      }
    }
    return out;
  }

  /// Converts any Arabic-Indic numerals in `input` to Western ASCII digits (`0-9`).
  static String toWesternDigits(Object input) =>
      format(input, useArabic: false);

  /// Normalizes Arabic characters (alef, teh marbuta, alef maksura) and digits
  /// so voice/text search matches reliably regardless of orthography.
  static String normalizeArabicSearch(String input) {
    var s = format(input, useArabic: false).trim().toLowerCase();
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    // Strip common Arabic diacritics
    s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
    return s;
  }
}
