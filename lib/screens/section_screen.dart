import 'package:material_ui/material_ui.dart';

import '../models/record.dart';
import '../theme/app_colors.dart';
import '../theme/section_style.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/record_actions.dart';
import '../widgets/record_tile.dart';
import '../widgets/repo_builder.dart';
import '../widgets/section_card.dart';
import 'record_detail_screen.dart';

/// Bir bölümün tüm kayıtları. Kayıtlar yalnızca kendi listesinin içinde
/// sürüklenerek veya menüden yukarı/aşağı taşınarak sıralanır; sıra
/// veritabanına yazılır.
class SectionScreen extends StatelessWidget {
  const SectionScreen({super.key, required this.style});

  final SectionStyle style;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(style.title),
      backgroundColor: style.soft,
      foregroundColor: style.dark,
    ),
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor: style.color,
      onPressed: () => openAddForm(context, style),
      icon: const Icon(Icons.add),
      label: const Text('Kayıt ekle'),
    ),
    body: RepoBuilder<List<Record>>(
      load: (repository) => loadSection(repository, style),
      builder: (context, records) => records.isEmpty
          ? EmptyState(
              icon: style.icon,
              title: 'Henüz kayıt yok',
              message: 'Yeni kayıt için “Kayıt ekle” düğmesine dokunun.',
            )
          : _ReorderableRecords(records),
    ),
  );
}

class _ReorderableRecords extends StatefulWidget {
  const _ReorderableRecords(this.records);

  final List<Record> records;

  @override
  State<_ReorderableRecords> createState() => _ReorderableRecordsState();
}

class _ReorderableRecordsState extends State<_ReorderableRecords> {
  late List<Record> _records = List.of(widget.records);

  @override
  void didUpdateWidget(_ReorderableRecords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.records != widget.records) {
      _records = List.of(widget.records);
    }
  }

  /// [to], taşınan öğe listeden çıkarıldıktan sonraki hedef sıradır.
  Future<void> _move(int from, int to) async {
    if (from == to || to < 0 || to >= _records.length) return;
    final repository = AppScope.of(context).repository;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _records.insert(to, _records.removeAt(from)));
    await runSafely(
      messenger,
      () => repository.reorder([for (final r in _records) r.id]),
    );
  }

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    padding: listPadding(context),
    buildDefaultDragHandles: false,
    header: const Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Text(
        'Sıralamak için ☰ tutamacını sürükleyin. İşlemler için kaydın '
        'üzerine basılı tutun.',
        style: metaStyle,
      ),
    ),
    itemCount: _records.length,
    onReorderItem: _move,
    itemBuilder: (context, index) {
      final record = _records[index];
      return AppCard(
        key: ValueKey(record.id),
        padding: const EdgeInsets.fromLTRB(14, 8, 2, 8),
        onTap: () => RecordDetailScreen.open(context, record.id),
        onLongPress: () => showRecordActions(
          context,
          record,
          canMoveUp: index > 0,
          canMoveDown: index < _records.length - 1,
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: RecordContent(record, maxLines: 3),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Icon(
                  Icons.drag_handle,
                  color: AppColors.textMuted,
                  semanticLabel: 'Sürükleyerek sırala',
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
