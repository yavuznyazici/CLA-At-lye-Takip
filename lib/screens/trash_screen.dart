import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../theme/app_colors.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/record_actions.dart';
import '../widgets/repo_builder.dart';
import 'record_detail_screen.dart';

/// Silinen kayıtlar. Kayıtlar buradan eski kategorilerine geri yüklenebilir
/// veya onay alınarak kalıcı silinebilir.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Çöp Kutusu')),
    body: RepoBuilder<List<Record>>(
      load: (repository) => repository.deletedRecords(),
      builder: (context, records) => records.isEmpty
          ? const EmptyState(
              icon: Icons.delete_outline,
              title: 'Çöp kutusu boş',
              message: 'Sildiğiniz kayıtlar burada saklanır.',
            )
          : ListView.builder(
              padding: listPadding(context, hasFab: false),
              itemCount: records.length,
              itemBuilder: (context, index) => _TrashCard(records[index]),
            ),
    ),
  );
}

class _TrashCard extends StatelessWidget {
  const _TrashCard(this.record);

  final Record record;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => RecordDetailScreen.open(context, record.id),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          record.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '${recordTypeLabel(record)} · Oluşturulma: '
          '${Day.formatTimestamp(record.createdAt)}',
          style: metaStyle,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => restoreRecord(
                ScaffoldMessenger.of(context),
                AppScope.of(context).repository,
                record,
              ),
              icon: const Icon(Icons.restore),
              label: const Text('Geri yükle'),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.error,
              ),
              onPressed: () => purgeRecord(context, record),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Kalıcı sil'),
            ),
          ],
        ),
      ],
    ),
  );
}
