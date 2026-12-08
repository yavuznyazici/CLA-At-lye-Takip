import 'package:material_ui/material_ui.dart';

import '../notifications/reminder_hub.dart';
import '../notifications/reminder_plan.dart';

/// "Ertele" için süre seçtirir (5/10/15/20/30 dakika) ve hatırlatmayı o süre
/// sonrasına kurar.
Future<void> showSnoozeDialog(
  BuildContext context,
  ReminderHub hub,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final minutes = await showDialog<int>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Kaç dakika ertelensin?'),
      children: [
        for (final option in ReminderPlan.snoozeOptions)
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            onPressed: () => Navigator.pop(context, option),
            child: Text('$option dakika', style: const TextStyle(fontSize: 17)),
          ),
        SimpleDialogOption(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
      ],
    ),
  );
  if (minutes == null) return;
  try {
    await hub.service.snooze(minutes);
    messenger.showSnackBar(
      SnackBar(content: Text('Hatırlatma $minutes dakika ertelendi')),
    );
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Ertelenemedi: $error')),
    );
  }
}
