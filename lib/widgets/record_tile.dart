import 'package:material_ui/material_ui.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../theme/app_colors.dart';
import 'common.dart';
import 'photo_widgets.dart';

/// Bir kaydın liste satırındaki özeti. Uzun metinler "…" ile kısalır; tamamı
/// ayrıntı ekranında görünür. Kapsayıcı (kart, ayraç) çağıran tarafından
/// belirlenir.
class RecordContent extends StatelessWidget {
  const RecordContent(this.record, {super.key, this.maxLines = 2});

  final Record record;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    switch (record.kind) {
      case RecordKind.fault:
        return _fault();
      case RecordKind.task:
        return _job();
      case RecordKind.note:
        return _note();
    }
  }

  Widget _fault() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FaultTitleRow(
        title: record.title,
        location: record.location,
        date: Day.format(record.recordDate),
        crest: record.crest,
      ),
      const SizedBox(height: 4),
      Text(
        record.description,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: bodyStyle,
      ),
      if (record.isDone)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_completedText(record), style: metaStyle),
        ),
      if (record.photo != null)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Icon(Icons.photo_outlined, size: 16, color: AppColors.textMuted),
              SizedBox(width: 4),
              Text('Fotoğraf var', style: metaStyle),
            ],
          ),
        ),
    ],
  );

  Widget _job() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        record.description,
        maxLines: maxLines + 1,
        overflow: TextOverflow.ellipsis,
        style: bodyStyle.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 3),
      Text(
        record.isDone
            ? _completedText(record)
            : 'Eklendi: ${Day.format(record.recordDate)}',
        style: metaStyle,
      ),
    ],
  );

  Widget _note() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (record.title.isNotEmpty)
              Text(
                record.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textStrong,
                ),
              ),
            Text(
              record.description,
              maxLines: maxLines + 1,
              overflow: TextOverflow.ellipsis,
              style: bodyStyle,
            ),
            const SizedBox(height: 3),
            Text(Day.format(record.recordDate), style: metaStyle),
          ],
        ),
      ),
      if (record.photo != null) ...[
        const SizedBox(width: 10),
        PhotoThumb(record.photo!),
      ],
    ],
  );
}

/// `Tamamlandı: 05.12.2026 14:30` (saat bilinmiyorsa yalnızca tarih).
String _completedText(Record record) {
  final at = record.completedAt;
  if (at != null) return 'Tamamlandı: ${Day.formatTimestamp(at)}';
  final day = record.completedDate;
  return day == null ? 'Tamamlandı' : 'Tamamlandı: ${Day.format(day)}';
}

/// Kaydın tamamlanma bilgisi (ayrıntı ve çöp kutusu ekranlarında da kullanılır).
String completedText(Record record) => _completedText(record);
