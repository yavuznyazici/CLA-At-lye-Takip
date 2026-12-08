import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../models/snapshot.dart';
import '../theme/app_colors.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/photo_widgets.dart';
import '../widgets/record_actions.dart';
import '../widgets/record_tile.dart';
import '../widgets/repo_builder.dart';

String recordTypeLabel(Record record) => switch (record.typeName) {
  'fault' => 'Açık Arıza',
  'completed' => 'Tamamlanan İş',
  'pending' => 'Bekleyen İş',
  _ => 'Kişisel Not',
};

/// Bir kaydın tüm ayrıntıları. Kayıt çöp kutusundaysa "Geri yükle" ve
/// "Kalıcı sil" işlemleri, değilse normal kayıt işlemleri sunulur.
class RecordDetailScreen extends StatelessWidget {
  const RecordDetailScreen({super.key, required this.recordId});

  final int recordId;

  static Future<void> open(BuildContext context, int recordId) =>
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RecordDetailScreen(recordId: recordId),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kayıt Detayı')),
    body: RepoBuilder<List<Record>>(
      load: (repository) async => [?await repository.find(recordId)],
      builder: (context, found) {
        if (found.isEmpty) {
          return const EmptyState(
            icon: Icons.delete_forever_outlined,
            title: 'Bu kayıt kalıcı olarak silindi',
          );
        }
        final record = found.first;
        final trashed = record.deletedAt != null;
        return ListView(
          padding: listPadding(context, hasFab: false),
          children: [
            DetailBody(
              badge: recordTypeLabel(record),
              title: record.title,
              description: record.description,
              photo: record.photo,
              crest: record.kind == RecordKind.fault ? record.crest : null,
              lines: [
                if (record.location.isNotEmpty) 'Konum: ${record.location}',
                'Oluşturulma: ${Day.formatTimestamp(record.createdAt)}',
                if (record.kind == RecordKind.fault)
                  'Arıza kayıt tarihi: ${Day.format(record.recordDate)}',
                if (record.isDone) completedText(record),
                if (record.archived) 'Bu kayıt arşivdedir.',
                if (trashed)
                  'Silinme: ${Day.formatTimestamp(record.deletedAt!)}',
              ],
            ),
            const SizedBox(height: 16),
            if (trashed) ...[
              FilledButton.icon(
                onPressed: () => restoreRecord(
                  ScaffoldMessenger.of(context),
                  AppScope.of(context).repository,
                  record,
                ),
                icon: const Icon(Icons.restore),
                label: const Text('Geri yükle'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: AppColors.error,
                ),
                onPressed: () => purgeRecord(context, record),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Kalıcı olarak sil'),
              ),
            ] else
              for (final action in actionsFor(context, record))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      foregroundColor: action.danger
                          ? AppColors.error
                          : AppColors.textStrong,
                    ),
                    onPressed: () =>
                        runSafely(ScaffoldMessenger.of(context), action.run),
                    icon: Icon(action.icon),
                    label: Text(action.label),
                  ),
                ),
          ],
        );
      },
    ),
  );
}

/// Arşiv kopyasının salt okunur görünümü. Tamamlanma saati varsa canlı
/// kayıttan okunur.
class SnapshotDetailScreen extends StatelessWidget {
  const SnapshotDetailScreen({super.key, required this.entry});

  final SnapshotEntry entry;

  String get _type => switch (entry.section) {
    SnapshotSection.openFault => 'Açık Arıza',
    SnapshotSection.done => 'Tamamlanan İş',
    SnapshotSection.pending => 'Bekleyen İş',
    SnapshotSection.noteDone => 'Kişisel Not',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Arşiv · ${Day.format(entry.day)}')),
    body: FutureBuilder<Record?>(
      future: AppScope.of(context).repository.find(entry.recordId),
      builder: (context, live) {
        final completedAt = live.data?.completedAt;
        return ListView(
          padding: listPadding(context, hasFab: false),
          children: [
            DetailBody(
              badge: _type,
              title: entry.title,
              description: entry.description,
              photo: entry.photo,
              crest: entry.kind == RecordKind.fault ? entry.crest : null,
              lines: [
                if (entry.location.isNotEmpty) 'Konum: ${entry.location}',
                'Kayıt tarihi: ${Day.format(entry.recordDate)}',
                if (completedAt != null)
                  'Tamamlanma: ${Day.formatTimestamp(completedAt)}'
                else if (entry.completedDate != null)
                  'Tamamlanma tarihi: ${Day.format(entry.completedDate!)}',
              ],
            ),
          ],
        );
      },
    ),
  );
}

class DetailBody extends StatelessWidget {
  const DetailBody({
    super.key,
    required this.title,
    required this.description,
    required this.photo,
    required this.lines,
    this.badge,
    this.crest,
  });

  final String? badge;
  final String title;
  final String description;
  final String? photo;
  final CrestStatus? crest;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (badge != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            badge!,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
            ),
          ),
        ),
      if (title.isNotEmpty) ...[
        SelectableText(
          title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
      ],
      if (crest != null) ...[
        Text(
          crest!.label,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: crestColor(crest!),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (description.isNotEmpty) ...[
        SelectableText(description, style: bodyStyle.copyWith(fontSize: 17)),
        const SizedBox(height: 12),
      ],
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(line, style: metaStyle.copyWith(fontSize: 14)),
        ),
      if (photo != null) ...[
        const SizedBox(height: 10),
        StoredPhoto(photo!, height: 280),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'Büyütmek için fotoğrafa dokunun.',
            style: metaStyle,
          ),
        ),
      ],
    ],
  );
}
