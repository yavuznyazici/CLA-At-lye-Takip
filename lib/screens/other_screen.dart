import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../models/record_event.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import '../widgets/repo_builder.dart';
import 'reminder_settings_screen.dart';
import 'share_screen.dart';
import 'trash_screen.dart';

String _kindLabel(RecordKind kind) => switch (kind) {
  RecordKind.fault => 'Arıza',
  RecordKind.task => 'İş',
  RecordKind.note => 'Kişisel not',
};

class OtherScreen extends StatelessWidget {
  const OtherScreen({super.key});

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget screen,
  ) => AppCard(
    padding: EdgeInsets.zero,
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    ),
    child: ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Diğer')),
    body: ListView(
      padding: listPadding(context, hasFab: false),
      children: [
        _item(
          context,
          Icons.history,
          'İşlem Geçmişi',
          'Kayıtlarda yapılan değişiklikler',
          const _HistoryScreen(),
        ),
        _item(
          context,
          Icons.delete_outline,
          'Çöp Kutusu',
          'Silinen kayıtları geri yükleyin',
          const TrashScreen(),
        ),
        _item(
          context,
          Icons.notifications_active_outlined,
          'Hatırlatma Ayarları',
          'Hafta içi 16:00 · izinler · deneme bildirimi',
          const ReminderSettingsScreen(),
        ),
        _item(
          context,
          Icons.image_outlined,
          'Rapor Önizleme',
          'Günlük JPG raporunu paylaşmadan önce görün',
          const ShareScreen(),
        ),
        _item(
          context,
          Icons.info_outline,
          'Kullanım ve Hakkında',
          'Kısa kullanım bilgileri',
          const _AboutScreen(),
        ),
      ],
    ),
  );
}

class _HistoryScreen extends StatelessWidget {
  const _HistoryScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('İşlem Geçmişi')),
    body: RepoBuilder<List<RecordEvent>>(
      load: (repository) => repository.events(),
      builder: (context, events) => events.isEmpty
          ? const EmptyState(icon: Icons.history, title: 'Henüz işlem yok')
          : ListView.builder(
              padding: listPadding(context, hasFab: false),
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];
                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_kindLabel(event.kind)} · ${event.type.label}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(event.label, style: bodyStyle),
                      const SizedBox(height: 4),
                      Text(Day.formatTimestamp(event.at), style: metaStyle),
                    ],
                  ),
                );
              },
            ),
    ),
  );
}

class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  static const List<(String, String)> _topics = [
    (
      'Kayıt işlemleri',
      'Kaydın üzerine basılı tutunca düzenleme, yukarı/aşağı taşıma, '
          'tamamlama ve silme seçenekleri açılır. Silinen kayıtlar çöp '
          'kutusuna gider.',
    ),
    (
      'Günlük arşiv',
      'Önceki günlerde tamamlanan işler otomatik olarak arşive taşınır; '
          'hiçbir kayıt silinmez. Geçmiş günler sonradan yapılan işlemlerle '
          'değişmez.',
    ),
    (
      'Rapor',
      'Ana ekrandaki “WhatsApp paylaş” düğmesi günlük raporu tek bir uzun JPG '
          'olarak hazırlar ve paylaşım menüsünü açar. Kişisel notlar ve arşiv '
          'rapora eklenmez.',
    ),
    (
      'Verileriniz',
      'Tüm kayıtlar yalnızca bu telefonda saklanır; internet gerekmez. '
          'Uygulamayı kaldırmak veya verilerini silmek kayıtları da siler.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kullanım ve Hakkında')),
    body: ListView(
      padding: listPadding(context, hasFab: false),
      children: [
        for (final (title, text) in _topics)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(text, style: bodyStyle),
              ],
            ),
          ),
        const Center(child: Text('Atölye Günlük 2.0.0', style: metaStyle)),
      ],
    ),
  );
}
