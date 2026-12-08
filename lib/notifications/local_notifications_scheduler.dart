import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';
import 'reminder_service.dart';

/// Arka planda (uygulama kapalıyken) "OK" gibi arayüzsüz eylemler için
/// gereken üst düzey işlev. "OK" bildirimi eklenti kapatır; ek iş gerekmez.
@pragma('vm:entry-point')
void reminderBackgroundResponse(NotificationResponse response) {}

/// [ReminderScheduler]'ın flutter_local_notifications ile gerçeklemesi.
class LocalNotificationsScheduler implements ReminderScheduler {
  LocalNotificationsScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const String channelId = 'daily_report_reminder';
  static const String actionOk = 'ok';
  static const String actionSnooze = 'snooze';

  /// `res/drawable/ic_stat_notify.xml`
  static const String smallIcon = 'ic_stat_notify';

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> initialize({
    required void Function(NotificationResponse response) onResponse,
  }) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(smallIcon),
      ),
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: reminderBackgroundResponse,
    );
  }

  /// Uygulama bir bildirim eylemiyle (ör. "Ertele") açıldıysa yanıtı verir.
  Future<NotificationResponse?> launchResponse() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse;
  }

  /// Android 13+ için bildirim iznini ister (eski sürümlerde işlem yapmaz).
  /// Zaten verilmişse sistem penceresi açılmaz.
  Future<bool> ensureNotificationPermission() async {
    final android = _android;
    if (android == null) return true;
    if (await android.areNotificationsEnabled() ?? false) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? true;

  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? true;

  /// Android 12+ "Alarmlar ve hatırlatıcılar" iznini ister (gerekirse sistem
  /// ayarlarını açar).
  Future<bool> requestExactAlarmPermission() async =>
      await _android?.requestExactAlarmsPermission() ?? true;

  Future<bool> openNotificationSettings() async =>
      await _android?.openAppNotificationSettings() ?? false;

  /// Tam zamanlı alarm izni yoksa yaklaşık zamanlı (birkaç dakika sapabilir)
  /// kurulur; böylece izin verilmese de hatırlatma kaybolmaz.
  Future<AndroidScheduleMode> _mode() async => await canScheduleExact()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  NotificationDetails get _details => const NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      'Günlük rapor hatırlatması',
      channelDescription: 'Hafta içi 16:00 atölye raporu hatırlatması',
      importance: Importance.high,
      priority: Priority.high,
      icon: smallIcon,
      category: AndroidNotificationCategory.reminder,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(actionOk, 'OK', cancelNotification: true),
        // Ertele süre seçimi uygulama içinde yapıldığı için arayüzü açar.
        AndroidNotificationAction(
          actionSnooze,
          'Ertele',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    ),
  );

  @override
  Future<Set<int>> pendingIds() async => {
    for (final request in await _plugin.pendingNotificationRequests())
      request.id,
  };

  @override
  Future<void> scheduleWeekly(int id, tz.TZDateTime first) async =>
      _plugin.zonedSchedule(
        id: id,
        title: ReminderPlan.title,
        body: ReminderPlan.body,
        scheduledDate: first,
        notificationDetails: _details,
        androidScheduleMode: await _mode(),
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'daily_report',
      );

  @override
  Future<void> scheduleOnce(int id, tz.TZDateTime at) async =>
      _plugin.zonedSchedule(
        id: id,
        title: ReminderPlan.title,
        body: ReminderPlan.body,
        scheduledDate: at,
        notificationDetails: _details,
        androidScheduleMode: await _mode(),
        payload: 'daily_report',
      );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  /// "Hatırlatma ayarları" ekranındaki deneme bildirimi.
  Future<void> showTest() => _plugin.show(
    id: 3000,
    title: ReminderPlan.title,
    body: ReminderPlan.body,
    notificationDetails: _details,
    payload: 'daily_report',
  );
}
