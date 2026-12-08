import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../models/snapshot.dart';
import '../theme/app_colors.dart';
import '../theme/section_style.dart';
import '../widgets/common.dart';
import '../widgets/repo_builder.dart';
import 'record_detail_screen.dart';
import 'share_screen.dart';

/// Günlere göre gruplanmış arşiv. Önce o gün tamamlanan iş adedi gösterilir.
class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Arşiv')),
    body: RepoBuilder<(String, List<ArchiveDay>)>(
      load: (repository) async =>
          (repository.today, await repository.archiveDays()),
      builder: (context, data) {
        final (today, days) = data;
        if (days.isEmpty) {
          return const EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Arşiv henüz boş',
            message: 'Tamamlanan işler günlere göre burada toplanır.',
          );
        }
        return ListView.builder(
          padding: listPadding(context, hasFab: false),
          itemCount: days.length,
          itemBuilder: (context, index) {
            final day = days[index];
            return AppCard(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ArchiveDayScreen(day: day.day),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${Day.formatLong(day.day)}'
                          '${day.day == today ? ' (Bugün)' : ''}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            'Açık arıza: ${day.openFaults}',
                            'Bekleyen: ${day.pending}',
                            if (day.doneNotes > 0) 'Not: ${day.doneNotes}',
                          ].join(' · '),
                          style: metaStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.doneSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${day.done} tamamlanan',
                      style: const TextStyle(
                        color: AppColors.doneDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ),
  );
}

class ArchiveDayScreen extends StatelessWidget {
  const ArchiveDayScreen({super.key, required this.day});

  final String day;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(Day.format(day)),
      actions: [
        IconButton(
          tooltip: 'Bu günün raporunu paylaş',
          icon: const Icon(Icons.share_outlined),
          onPressed: () => shareDayReport(context, day: day),
        ),
      ],
    ),
    body: RepoBuilder<DaySnapshot>(
      load: (repository) => repository.snapshot(day),
      builder: (context, snapshot) => ListView(
        padding: listPadding(context, hasFab: false),
        children: [
          ..._section(context, SectionStyle.done, snapshot.done),
          ..._section(context, SectionStyle.fault, snapshot.openFaults),
          ..._section(context, SectionStyle.pending, snapshot.pending),
          ..._section(
            context,
            SectionStyle.note,
            snapshot.doneNotes,
            title: 'O Gün Tamamlanan Kişisel Notlar',
          ),
        ],
      ),
    ),
  );

  List<Widget> _section(
    BuildContext context,
    SectionStyle style,
    List<SnapshotEntry> entries, {
    String? title,
  }) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
      child: Row(
        children: [
          Icon(style.icon, color: style.color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${title ?? style.title} (${entries.length})',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: style.dark,
              ),
            ),
          ),
        ],
      ),
    ),
    if (entries.isEmpty)
      const Padding(
        padding: EdgeInsets.only(left: 2, bottom: 6),
        child: Text('Kayıt yok', style: metaStyle),
      ),
    for (final entry in entries) _EntryCard(entry),
  ];
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry);

  final SnapshotEntry entry;

  @override
  Widget build(BuildContext context) {
    final isFault = entry.kind == RecordKind.fault;
    final completed = entry.completedDate;
    return AppCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SnapshotDetailScreen(entry: entry),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isFault) ...[
            FaultTitleRow(
              title: entry.title,
              location: entry.location,
              date: Day.format(entry.recordDate),
              crest: entry.crest,
            ),
            const SizedBox(height: 4),
          ] else if (entry.title.isNotEmpty) ...[
            Text(
              entry.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
          ],
          if (entry.description.isNotEmpty)
            Text(
              entry.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: bodyStyle,
            ),
          const SizedBox(height: 4),
          Text(
            [
              if (!isFault && entry.location.isNotEmpty) entry.location,
              'Kayıt: ${Day.format(entry.recordDate)}',
              if (completed != null) 'Tamamlanma: ${Day.format(completed)}',
            ].join(' · '),
            style: metaStyle,
          ),
        ],
      ),
    );
  }
}
