/// Gün hesapları. Veritabanında günler `yyyy-MM-dd` metni olarak tutulur;
/// bu biçim alfabetik sıralandığında kronolojik sırayı da verir.
class Day {
  const Day._();

  static String key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime parse(String key) {
    final parts = key.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  /// `05.12.2026`
  static String format(String key) {
    final date = parse(key);
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  static const _weekdays = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  static String weekday(String key) => _weekdays[parse(key).weekday - 1];

  /// `05.12.2026 Cumartesi`
  static String formatLong(String key) => '${format(key)} ${weekday(key)}';

  /// Takvim günü ekler. Saat dilimi / yaz saati kaymalarından etkilenmez.
  static String addDays(String key, int days) {
    final date = parse(key);
    return Day.key(DateTime(date.year, date.month, date.day + days));
  }

  /// `05.12.2026 14:30`
  static String formatTimestamp(String iso) {
    final time = DateTime.parse(iso);
    return '${format(key(time))} '
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }
}
