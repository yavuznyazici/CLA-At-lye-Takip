import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';

/// Bildirim altyapısı için dar arayüz. Gerçek uygulaması
/// `LocalNotificationsScheduler`, testlerde sahte bir sınıf kullanılır.
abstract class ReminderScheduler {
  Future<Set<int>> pendingIds();

  /// [first] anında başlayıp her hafta aynı gün ve saatte tekrarlanır.
  Future<void> scheduleWeekly(int id, tz.TZDateTime first);

  /// Tek seferlik bildirim.
  Future<void> scheduleOnce(int id, tz.TZDateTime at);

  Future<void> cancel(int id);
}

/// Hatırlatma planını altyapıya uygular.
class ReminderService {
  ReminderService(this._scheduler, {tz.TZDateTime Function()? now})
    : _now = now ?? (() => tz.TZDateTime.now(ReminderPlan.location));

  final ReminderScheduler _scheduler;
  final tz.TZDateTime Function() _now;

  /// Planlamayı denetler ve eksik olanı kurar. Uygulama her açıldığında
  /// çağrılır; var olan bildirimlere dokunmaz (çift bildirim oluşmaz).
  Future<void> ensureScheduled() async {
    final pending = await _scheduler.pendingIds();
    for (final id in ReminderPlan.weekendIds) {
      if (pending.contains(id)) await _scheduler.cancel(id);
    }
    final now = _now();
    for (final weekday in ReminderPlan.weekdays) {
      final id = ReminderPlan.idFor(weekday);
      if (pending.contains(id)) continue;
      await _scheduler.scheduleWeekly(
        id,
        ReminderPlan.nextOccurrence(now, weekday),
      );
    }
  }

  /// Hatırlatmayı [minutes] dakika sonraya erteler. Önceki ertelemenin
  /// yerine geçer.
  Future<tz.TZDateTime> snooze(int minutes) async {
    final at = ReminderPlan.snoozeTime(_now(), minutes);
    await _scheduler.scheduleOnce(ReminderPlan.snoozeId, at);
    return at;
  }
}
