import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'data/app_database.dart';
import 'data/photo_store.dart';
import 'data/records_repository.dart';
import 'notifications/reminder_hub.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_scope.dart';
import 'widgets/snooze_dialog.dart';

class AtolyeApp extends StatefulWidget {
  const AtolyeApp({super.key});

  @override
  State<AtolyeApp> createState() => _AtolyeAppState();
}

class _Services {
  const _Services(this.repository, this.photos, this.reminders);

  final RecordsRepository repository;
  final PhotoStore photos;
  final Future<ReminderHub> reminders;
}

class _AtolyeAppState extends State<AtolyeApp> with WidgetsBindingObserver {
  late Future<_Services> _services;
  RecordsRepository? _repository;
  Future<ReminderHub>? _reminders;
  Timer? _dayWatcher;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  int _handledSnoozes = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _services = _open();
    // Uygulama gece yarısı açık kalırsa yeni güne geçişi yakalar.
    _dayWatcher = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_syncDay()),
    );
  }

  Future<_Services> _open() async {
    // Uygulamaya özel, kalıcı klasör (/data/data/<paket>/databases).
    final root = await getDatabasesPath();
    // Takılma olursa sonsuz dönmek yerine hata ve "Tekrar dene" gösterilir.
    final database = await AppDatabase.open(
      databaseFactory,
      p.join(root, AppDatabase.fileName),
    ).timeout(const Duration(seconds: 40));
    final repository = RecordsRepository(database);
    await repository.sync().timeout(const Duration(seconds: 40));
    _repository = repository;
    // Bildirimler arka planda başlar; uygulamanın açılışını geciktirmez.
    final reminders = _reminders ??= _startReminders();
    return _Services(
      repository,
      PhotoStore(Directory(p.join(root, 'photos'))),
      reminders,
    );
  }

  Future<ReminderHub> _startReminders() async {
    final hub = await ReminderHub.start();
    hub.snoozeRequests.addListener(() => _onSnoozeRequested(hub));
    // Uygulama "Ertele" eylemiyle açıldıysa istek daha dinleyici eklenmeden
    // gelmiş olabilir.
    _onSnoozeRequested(hub);
    return hub;
  }

  /// "Ertele" seçildikçe süre seçim penceresini açar.
  void _onSnoozeRequested(ReminderHub hub) {
    if (hub.snoozeRequests.value <= _handledSnoozes) return;
    _handledSnoozes = hub.snoozeRequests.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        unawaited(showSnoozeDialog(context, hub));
      } else {
        // Ekran henüz hazır değil; bir sonraki karede yeniden dene.
        _handledSnoozes--;
        Future<void>.delayed(
          const Duration(milliseconds: 400),
          () => _onSnoozeRequested(hub),
        );
      }
    });
  }

  Future<void> _syncDay() async {
    try {
      await _repository?.syncIfDayChanged();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncDay());
      // Uygulama her öne geldiğinde hatırlatma planlaması denetlenir.
      final reminders = _reminders;
      if (reminders != null) {
        unawaited(
          reminders.then((hub) => hub.recheck()).catchError((Object _) {}),
        );
      }
    }
  }

  @override
  void dispose() {
    _dayWatcher?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Services>(
    future: _services,
    builder: (context, snapshot) {
      final services = snapshot.data;
      // navigatorKey yalnızca asıl uygulamada kullanılır. Açılış ekranındaki
      // MaterialApp aynı anahtarı taşırsa Flutter eski Navigator'ı (ve içindeki
      // açılış ekranını) yeni uygulamaya taşır ve ekran sonsuza dek açılışta
      // kalır.
      final app = MaterialApp(
        navigatorKey: services != null ? _navigatorKey : null,
        title: 'Atölye Günlük',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: services != null
            ? const HomeScreen()
            : _StartupScreen(
                error: snapshot.error,
                onRetry: () => setState(() => _services = _open()),
              ),
      );
      if (services == null) return app;
      return AppScope(
        repository: services.repository,
        photos: services.photos,
        reminders: services.reminders,
        child: app,
      );
    },
  );
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: error == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Veritabanı açılamadı. Kayıtlarınız silinmedi.\n\n$error',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
      ),
    ),
  );
}
