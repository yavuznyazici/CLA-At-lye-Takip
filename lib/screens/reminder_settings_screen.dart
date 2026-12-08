import 'package:material_ui/material_ui.dart';

import '../notifications/reminder_hub.dart';
import '../notifications/reminder_plan.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/record_actions.dart';
import '../widgets/snooze_dialog.dart';

/// Hatırlatma durumu, izinler ve deneme bildirimi.
class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key});

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  Future<_Status>? _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _status ??= _load();
  }

  Future<_Status> _load() async {
    final hub = await AppScope.of(context).reminders;
    final scheduler = hub.scheduler;
    final pending = await scheduler.pendingIds();
    return _Status(
      hub: hub,
      notificationsEnabled: await scheduler.notificationsEnabled(),
      exactAllowed: await scheduler.canScheduleExact(),
      weekdayCount: [
        for (final weekday in ReminderPlan.weekdays)
          if (pending.contains(ReminderPlan.idFor(weekday))) weekday,
      ].length,
    );
  }

  void _reload() => setState(() => _status = _load());

  Future<void> _run(Future<void> Function() action) async {
    await runSafely(ScaffoldMessenger.of(context), action);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hatırlatma Ayarları')),
    body: FutureBuilder<_Status>(
      future: _status,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyState(
            icon: Icons.error_outline,
            title: 'Durum okunamadı',
            message: '${snapshot.error}',
          );
        }
        final status = snapshot.data;
        if (status == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final hub = status.hub;
        return ListView(
          padding: listPadding(context, hasFab: false),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Atölye Raporunu Doldur',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Hafta içi (Pazartesi–Cuma) her gün saat 16:00, '
                    '${ReminderPlan.timeZoneName} saat dilimi. Hafta sonu '
                    'hatırlatma yapılmaz.',
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 8),
                  _line(
                    status.weekdayCount == ReminderPlan.weekdays.length,
                    'Planlama: ${status.weekdayCount}/'
                    '${ReminderPlan.weekdays.length} gün kurulu',
                  ),
                  _line(
                    status.notificationsEnabled,
                    status.notificationsEnabled
                        ? 'Bildirim izni verilmiş'
                        : 'Bildirim izni verilmemiş',
                  ),
                  _line(
                    status.exactAllowed,
                    status.exactAllowed
                        ? 'Tam zamanında bildirim izni var'
                        : 'Tam zamanlı alarm izni yok; bildirim birkaç dakika '
                              'gecikebilir',
                  ),
                  ValueListenableBuilder<Object?>(
                    valueListenable: hub.error,
                    builder: (context, error, _) => error == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Hata: $error',
                              style: const TextStyle(color: Color(0xFFB00020)),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            if (!status.notificationsEnabled)
              _button(
                Icons.notifications_active_outlined,
                'Bildirim izni iste',
                () => _run(() async {
                  final granted = await hub.scheduler
                      .ensureNotificationPermission();
                  if (!granted) await hub.scheduler.openNotificationSettings();
                  await hub.recheck();
                }),
              ),
            if (!status.exactAllowed)
              _button(
                Icons.alarm,
                'Alarmlar ve hatırlatıcılar iznini aç',
                () => _run(() async {
                  await hub.scheduler.requestExactAlarmPermission();
                }),
              ),
            _button(
              Icons.refresh,
              'Planlamayı yeniden kontrol et',
              () => _run(hub.recheck),
            ),
            _button(
              Icons.notification_add_outlined,
              'Deneme bildirimi gönder',
              () => _run(hub.scheduler.showTest),
            ),
            _button(
              Icons.snooze,
              'Ertelemeyi dene (5–30 dk)',
              () => showSnoozeDialog(context, hub),
            ),
          ],
        );
      },
    ),
  );

  Widget _line(bool ok, String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          ok ? Icons.check_circle : Icons.warning_amber_rounded,
          size: 20,
          color: ok ? const Color(0xFF2E7D32) : const Color(0xFFB7791F),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: metaStyle.copyWith(fontSize: 14))),
      ],
    ),
  );

  Widget _button(IconData icon, String label, VoidCallback onPressed) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      );
}

class _Status {
  const _Status({
    required this.hub,
    required this.notificationsEnabled,
    required this.exactAllowed,
    required this.weekdayCount,
  });

  final ReminderHub hub;
  final bool notificationsEnabled;
  final bool exactAllowed;
  final int weekdayCount;
}
