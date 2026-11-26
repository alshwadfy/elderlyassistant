/// Date & time display helpers supporting both Arabic (RTL) and English (LTR).
class DateFormatters {
  const DateFormatters._();

  static const List<String> _arDays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> _arMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> _enDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _enMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatFullDate(DateTime date, {required bool isArabic}) {
    final dayName = isArabic
        ? _arDays[date.weekday - 1]
        : _enDays[date.weekday - 1];
    final monthName = isArabic
        ? _arMonths[date.month - 1]
        : _enMonths[date.month - 1];
    if (isArabic) {
      return '$dayName ${date.day} $monthName ${date.year}';
    }
    return '$dayName, $monthName ${date.day}, ${date.year}';
  }

  static String formatShortDate(DateTime date, {required bool isArabic}) {
    final monthName = isArabic
        ? _arMonths[date.month - 1]
        : _enMonths[date.month - 1];
    return isArabic
        ? '${date.day} $monthName ${date.year}'
        : '$monthName ${date.day}, ${date.year}';
  }

  static String formatTime(DateTime date, {required bool isArabic}) {
    final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final isAm = date.hour < 12;
    final period = isArabic ? (isAm ? 'ص' : 'م') : (isAm ? 'AM' : 'PM');
    return '$hour12:$minute $period';
  }
}
