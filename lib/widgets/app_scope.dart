import 'package:material_ui/material_ui.dart';

import '../data/photo_store.dart';
import '../data/records_repository.dart';
import '../notifications/reminder_hub.dart';

/// Veri katmanını ve hatırlatma altyapısını ekranlara ulaştırır.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repository,
    required this.photos,
    required this.reminders,
    required super.child,
  });

  final RecordsRepository repository;
  final PhotoStore photos;

  /// Bildirim altyapısı arka planda başlar; açılışı beklemez.
  final Future<ReminderHub> reminders;

  static AppScope of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      repository != oldWidget.repository ||
      photos != oldWidget.photos ||
      reminders != oldWidget.reminders;
}
