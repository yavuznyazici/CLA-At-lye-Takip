import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../theme/app_colors.dart';
import '../theme/section_style.dart';
import '../widgets/common.dart';
import '../widgets/repo_builder.dart';
import '../widgets/section_card.dart';
import 'archive_screen.dart';
import 'other_screen.dart';
import 'section_screen.dart';
import 'share_screen.dart';
import 'trash_screen.dart';

class _HomeData {
  const _HomeData(this.today, this.lists, this.trashCount);

  final String today;
  final Map<SectionStyle, List<Record>> lists;
  final int trashCount;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static void _push(BuildContext context, Widget screen) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => screen),
  );

  Future<void> _newRecord(BuildContext context) async {
    final style = await showModalBottomSheet<SectionStyle>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Hangi kategoriye eklenecek?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              for (final style in SectionStyle.values)
                ListTile(
                  minTileHeight: 58,
                  leading: CircleAvatar(
                    backgroundColor: style.soft,
                    child: Icon(style.icon, color: style.color),
                  ),
                  title: Text(
                    style.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, style),
                ),
            ],
          ),
        ),
      ),
    );
    if (style != null && context.mounted) await openAddForm(context, style);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 16,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/icon/app_icon.png',
              width: 36,
              height: 36,
            ),
          ),
          const SizedBox(width: 12),
          const Flexible(
            child: Text(
              'Atölye Günlük',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _newRecord(context),
      icon: const Icon(Icons.add),
      label: const Text('Yeni kayıt'),
    ),
    body: SafeArea(
      child: RepoBuilder<_HomeData>(
        load: (repository) async {
          final lists = <SectionStyle, List<Record>>{};
          for (final style in SectionStyle.values) {
            lists[style] = await loadSection(repository, style);
          }
          return _HomeData(
            repository.today,
            lists,
            (await repository.deletedRecords()).length,
          );
        },
        builder: (context, data) => ListView(
          padding: listPadding(context).copyWith(top: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
              child: Text(
                Day.formatLong(data.today),
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TopButton(
                  icon: Icons.inventory_2_outlined,
                  label: 'Arşiv',
                  onTap: () => _push(context, const ArchiveScreen()),
                ),
                _TopButton(
                  icon: Icons.delete_outline,
                  label: 'Çöp Kutusu',
                  count: data.trashCount,
                  onTap: () => _push(context, const TrashScreen()),
                ),
                _TopButton(
                  icon: Icons.more_horiz,
                  label: 'Diğer',
                  onTap: () => _push(context, const OtherScreen()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1FA855),
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: () => shareDayReport(context),
              icon: const Icon(Icons.share),
              label: const Text('WhatsApp paylaş'),
            ),
            const SizedBox(height: 16),
            for (final style in SectionStyle.values)
              SectionCard(
                style: style,
                records: data.lists[style]!,
                onAdd: () => openAddForm(context, style),
                onOpenAll: () => _push(context, SectionScreen(style: style)),
              ),
          ],
        ),
      ),
    ),
  );
}

class _TopButton extends StatelessWidget {
  const _TopButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: AppColors.textStrong,
      side: const BorderSide(color: AppColors.border),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 20),
    label: Text(count != null && count! > 0 ? '$label ($count)' : label),
  );
}
