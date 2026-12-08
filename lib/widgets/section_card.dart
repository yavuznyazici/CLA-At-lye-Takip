import 'package:material_ui/material_ui.dart';

import '../data/records_repository.dart';
import '../models/record.dart';
import '../screens/record_detail_screen.dart';
import '../screens/record_form_screen.dart';
import '../theme/app_colors.dart';
import '../theme/section_style.dart';
import 'common.dart';
import 'record_actions.dart';
import 'record_tile.dart';

/// Bölümün kayıtlarını kendi sırasıyla okur.
Future<List<Record>> loadSection(
  RecordsRepository repository,
  SectionStyle style,
) => switch (style) {
  SectionStyle.fault => repository.openFaults(),
  SectionStyle.done => repository.completedJobs(),
  SectionStyle.pending => repository.pendingJobs(),
  SectionStyle.note => repository.notes(),
};

/// Bölüme uygun kayıt formunu açar.
Future<void> openAddForm(BuildContext context, SectionStyle style) {
  final screen = switch (style) {
    SectionStyle.fault => const RecordFormScreen(kind: RecordKind.fault),
    SectionStyle.done => const RecordFormScreen(
      kind: RecordKind.task,
      completed: true,
    ),
    SectionStyle.pending => const RecordFormScreen(kind: RecordKind.task),
    SectionStyle.note => const RecordFormScreen(kind: RecordKind.note),
  };
  return Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => screen),
  );
}

/// Ana ekrandaki renkli bölüm kartı: başlık, sayaç, "+" düğmesi ve kendi
/// kayıt listesi. Kart yalnızca ilk [previewCount] kaydı gösterir; tamamı
/// "Tümünü gör" ile açılır.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.style,
    required this.records,
    required this.onAdd,
    required this.onOpenAll,
    this.previewCount = 5,
  });

  final SectionStyle style;
  final List<Record> records;
  final VoidCallback onAdd;
  final VoidCallback onOpenAll;
  final int previewCount;

  @override
  Widget build(BuildContext context) {
    final shown = records.take(previewCount).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: style.color.withValues(alpha: 0.55)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text('Henüz kayıt yok', style: metaStyle),
                )
              else
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: AppColors.border),
                  _row(context, shown[i], i),
                ],
              _footer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Material(
    color: style.soft,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          Icon(style.icon, color: style.color, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              style.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: style.dark,
              ),
            ),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 30),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: style.color,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${records.length}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Kayıt ekle',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onAdd,
            icon: Icon(Icons.add_circle, color: style.color, size: 30),
          ),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context, Record record, int index) => InkWell(
    onTap: () => RecordDetailScreen.open(context, record.id),
    onLongPress: () => showRecordActions(
      context,
      record,
      canMoveUp: index > 0,
      canMoveDown: index < records.length - 1,
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: RecordContent(record),
    ),
  );

  Widget _footer() => Padding(
    padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: style.dark,
            minimumSize: const Size(48, 48),
          ),
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Kayıt ekle'),
        ),
        if (records.length > previewCount)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: style.dark,
              minimumSize: const Size(48, 48),
            ),
            onPressed: onOpenAll,
            child: Text('Tümünü gör (${records.length})'),
          )
        else if (records.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: style.dark,
              minimumSize: const Size(48, 48),
            ),
            onPressed: onOpenAll,
            child: const Text('Sırala / aç'),
          ),
      ],
    ),
  );
}
