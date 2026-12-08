import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'local_notifications_scheduler.dart';
import 'reminder_plan.dart';
import 'reminder_service.dart';

/// Bildirim altyapısını başlatır ve uygulama ile köprü kurar.
///
/// Bildirim sorunları uygulamanın kendisini engellemez: hata [error] içinde
/// saklanır ve "Hatırlatma ayarları" ekranında gösterilir.
class ReminderHub {
  ReminderHub._(this.scheduler) : service = ReminderService(scheduler);

  final LocalNotificationsScheduler scheduler;
  final ReminderService service;

  /// "Ertele" eylemi seçildikçe artar; uygulama süre seçim penceresini açar.
  final ValueNotifier<int> snoozeRequests = ValueNotifier<int>(0);

  /// Son başlatma/planlama hatası (varsa).
  final ValueNotifier<Object?> error = ValueNotifier<Object?>(null);

  static Future<ReminderHub> start() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(ReminderPlan.timeZoneName));

    final hub = ReminderHub._(LocalNotificationsScheduler());
    try {
      await hub.scheduler.initialize(onResponse: hub._onResponse);
      final launch = await hub.scheduler.launchResponse();
      if (launch != null) hub._onResponse(launch);
      await hub.scheduler.ensureNotificationPermission();
      await hub.service.ensureScheduled();
    } catch (error) {
      hub.error.value = error;
    }
    return hub;
  }

  /// Uygulama her öne geldiğinde planlamayı yeniden denetler.
  Future<void> recheck() async {
    try {
      await service.ensureScheduled();
      error.value = null;
    } catch (e) {
      error.value = e;
    }
  }

  void _onResponse(NotificationResponse response) {
    if (response.actionId == LocalNotificationsScheduler.actionSnooze) {
      snoozeRequests.value++;
    }
  }
}
