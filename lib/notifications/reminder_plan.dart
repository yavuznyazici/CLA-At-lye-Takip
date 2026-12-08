import 'package:timezone/timezone.dart' as tz;

/// Günlük hatırlatma kuralları. Saf Dart; test edilebilir.
///
/// * Hafta içi (Pazartesi–Cuma) her gün 16:00, Europe/Istanbul saatiyle.
/// * Her hafta günü için ayrı, haftalık tekrar eden bir bildirim kurulur;
///   cumartesi ve pazar için hiçbir rutin bildirim kurulmaz.
class ReminderPlan {
  const ReminderPlan._();

  static const String timeZoneName = 'Europe/Istanbul';
  static const int hour = 16;
  static const int minute = 0;

  static const String title = 'Atölye Raporunu Doldur';
  static const String body =
      'Günlük atölye raporunu doldurmayı ve paylaşmayı unutmayın.';

  /// `DateTime.monday` … `DateTime.friday`.
  static const List<int> weekdays = [
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];

  /// "Ertele" seçenekleri (dakika).
  static const List<int> snoozeOptions = [5, 10, 15, 20, 30];

  static const int weeklyIdBase = 1000;

  /// Ertelenen hatırlatma için tek, sabit bildirim kimliği.
  static const int snoozeId = 2000;

  /// Hafta günü → bildirim kimliği (Pazartesi 1001 … Cuma 1005).
  static int idFor(int weekday) => weeklyIdBase + weekday;

  /// Eski veya hatalı kurulmuş olabilecek hafta sonu kimlikleri.
  static List<int> get weekendIds => [
    idFor(DateTime.saturday),
    idFor(DateTime.sunday),
  ];

  static tz.Location get location => tz.getLocation(timeZoneName);

  /// [weekday] gününün [now] anından sonraki ilk saat 16:00 zamanı.
  static tz.TZDateTime nextOccurrence(tz.TZDateTime now, int weekday) {
    final local = tz.TZDateTime.from(now, now.location);
    var candidate = tz.TZDateTime(
      local.location,
      local.year,
      local.month,
      local.day,
      hour,
      minute,
    );
    for (var i = 0; i < 8; i++) {
      if (candidate.weekday == weekday && candidate.isAfter(local)) {
        return candidate;
      }
      candidate = tz.TZDateTime(
        local.location,
        candidate.year,
        candidate.month,
        candidate.day + 1,
        hour,
        minute,
      );
    }
    throw StateError('Hatırlatma zamanı hesaplanamadı');
  }

  /// Erteleme: [minutes] dakika sonrası.
  static tz.TZDateTime snoozeTime(tz.TZDateTime now, int minutes) {
    if (!snoozeOptions.contains(minutes)) {
      throw ArgumentError.value(minutes, 'minutes', 'Geçersiz erteleme süresi');
    }
    return now.add(Duration(minutes: minutes));
  }
}
