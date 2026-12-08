import 'package:atolye_gunluk/notifications/reminder_plan.dart';
import 'package:atolye_gunluk/notifications/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class FakeScheduler implements ReminderScheduler {
  final Set<int> pending = {};
  final Map<int, tz.TZDateTime> weekly = {};
  final Map<int, tz.TZDateTime> once = {};
  final List<int> cancelled = [];

  @override
  Future<Set<int>> pendingIds() async => {...pending};

  @override
  Future<void> scheduleWeekly(int id, tz.TZDateTime first) async {
    pending.add(id);
    weekly[id] = first;
  }

  @override
  Future<void> scheduleOnce(int id, tz.TZDateTime at) async {
    pending.add(id);
    once[id] = at;
  }

  @override
  Future<void> cancel(int id) async {
    pending.remove(id);
    cancelled.add(id);
  }
}

void main() {
  late tz.Location istanbul;
  late FakeScheduler scheduler;
  late tz.TZDateTime now;
  late ReminderService service;

  setUp(() {
    tz_data.initializeTimeZones();
    istanbul = tz.getLocation(ReminderPlan.timeZoneName);
    // 5 Aralık 2026 Cumartesi
    now = tz.TZDateTime(istanbul, 2026, 12, 5, 10);
    scheduler = FakeScheduler();
    service = ReminderService(scheduler, now: () => now);
  });

  test('plan yalnızca Pazartesi–Cuma günlerini kapsar', () {
    expect(ReminderPlan.weekdays, [1, 2, 3, 4, 5]);
    expect(ReminderPlan.weekdays.contains(DateTime.saturday), isFalse);
    expect(ReminderPlan.weekdays.contains(DateTime.sunday), isFalse);
    expect(ReminderPlan.hour, 16);
    expect(ReminderPlan.minute, 0);
    expect(ReminderPlan.timeZoneName, 'Europe/Istanbul');
    expect(ReminderPlan.title, 'Atölye Raporunu Doldur');
  });

  test('her hafta günü için ilk zaman doğru gün ve saat 16:00 olur', () {
    for (final weekday in ReminderPlan.weekdays) {
      final at = ReminderPlan.nextOccurrence(now, weekday);
      expect(at.weekday, weekday);
      expect(at.hour, 16);
      expect(at.minute, 0);
      expect(at.isAfter(now), isTrue);
      expect(at.timeZoneOffset, const Duration(hours: 3));
      expect(at.location.name, 'Europe/Istanbul');
    }
    expect(ReminderPlan.nextOccurrence(now, DateTime.monday).day, 7);
    expect(ReminderPlan.nextOccurrence(now, DateTime.friday).day, 11);
  });

  test('bugünün 16:00 zamanı geçtiyse bir sonraki hafta kurulur', () {
    final fridayBefore = tz.TZDateTime(istanbul, 2026, 12, 11, 15, 59);
    final fridayAfter = tz.TZDateTime(istanbul, 2026, 12, 11, 16);
    expect(ReminderPlan.nextOccurrence(fridayBefore, DateTime.friday).day, 11);
    expect(ReminderPlan.nextOccurrence(fridayAfter, DateTime.friday).day, 18);
  });

  test('ay ve yıl sonunu doğru aşar', () {
    final late = tz.TZDateTime(istanbul, 2026, 12, 31, 17);
    final at = ReminderPlan.nextOccurrence(late, DateTime.monday);
    expect((at.year, at.month, at.day), (2027, 1, 4));
  });

  test('açılışta yalnızca hafta içi 5 bildirim kurulur', () async {
    await service.ensureScheduled();
    expect(scheduler.weekly.keys.toSet(), {1001, 1002, 1003, 1004, 1005});
    expect(scheduler.weekly.containsKey(1006), isFalse);
    expect(scheduler.weekly.containsKey(1007), isFalse);
    for (final entry in scheduler.weekly.entries) {
      expect(entry.value.weekday, entry.key - ReminderPlan.weeklyIdBase);
      expect(entry.value.weekday <= DateTime.friday, isTrue);
    }
  });

  test('yeniden açılışta var olanlar tekrar kurulmaz, eksik olan kurulur', () async {
    await service.ensureScheduled();
    scheduler.weekly.clear();
    await service.ensureScheduled();
    expect(scheduler.weekly, isEmpty, reason: 'çift bildirim oluşmamalı');

    scheduler.pending.remove(1003);
    await service.ensureScheduled();
    expect(scheduler.weekly.keys, [1003]);
    expect(scheduler.weekly[1003]!.weekday, DateTime.wednesday);
  });

  test('hafta sonu için kurulmuş bildirim varsa iptal edilir', () async {
    scheduler.pending.addAll([1006, 1007]);
    await service.ensureScheduled();
    expect(scheduler.cancelled, containsAll([1006, 1007]));
    expect(scheduler.pending.contains(1006), isFalse);
    expect(scheduler.pending.contains(1007), isFalse);
  });

  test('erteleme seçeneklerinin her biri doğru süreyle bildirim kurar', () async {
    expect(ReminderPlan.snoozeOptions, [5, 10, 15, 20, 30]);
    for (final minutes in ReminderPlan.snoozeOptions) {
      now = tz.TZDateTime(istanbul, 2026, 12, 7, 16, 2);
      final at = await service.snooze(minutes);
      expect(scheduler.once[ReminderPlan.snoozeId], at);
      expect(at.difference(now), Duration(minutes: minutes));
    }
    expect(scheduler.once, hasLength(1), reason: 'önceki erteleme değiştirilir');
  });

  test('geçersiz erteleme süresi reddedilir', () async {
    await expectLater(service.snooze(7), throwsA(isA<ArgumentError>()));
    expect(scheduler.once, isEmpty);
  });

  test('erteleme 16:55 gibi saat sınırlarını aşabilir', () async {
    now = tz.TZDateTime(istanbul, 2026, 12, 7, 23, 45);
    final at = await service.snooze(30);
    expect((at.day, at.hour, at.minute), (8, 0, 15));
  });
}
