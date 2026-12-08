import 'package:sqflite_common/sqlite_api.dart';

import '../core/day.dart';
import '../models/record.dart';
import '../models/snapshot.dart';

/// Günlük arşiv kuralları.
///
/// * Bugünün arşivi, her işlemden sonra güncel kayıtlardan yeniden kurulur.
/// * Geçmiş günler dondurulmuştur: bir arıza sonradan tamamlansa veya
///   silinse bile o günlerde "açık arıza" olarak kalır.
/// * Uygulamanın hiç açılmadığı günler, son bilinen durumla doldurulur; açık
///   arızalar ve bekleyen işler böylece gün atlamaz.
/// * Telefon tarihi geriye alınırsa eski günlerin üzerine yazılmaz, yalnızca
///   eksik kayıtlar eklenir.
class SnapshotStore {
  const SnapshotStore();

  static const String _lastDayKey = 'last_snapshot_day';

  /// Uzun süre kullanılmayan (veya tarihi yanlış ayarlanan) telefonlarda
  /// doldurulacak en fazla gün sayısı.
  static const int maxBackfillDays = 400;

  /// Herhangi bir değişiklikten ÖNCE çağrılır: son arşivlenen günden bugüne
  /// kadar olan eksik günleri mevcut durumla doldurur.
  Future<void> rollOver(DatabaseExecutor db, String today) async {
    final last = await _lastDay(db);
    if (last == null || last.compareTo(today) >= 0) return;

    var day = Day.addDays(last, 1);
    final earliest = Day.addDays(today, -maxBackfillDays);
    if (day.compareTo(earliest) < 0) day = earliest;

    while (day.compareTo(today) <= 0) {
      await _rebuild(db, day);
      day = Day.addDays(day, 1);
    }
    await _setLastDay(db, today);
  }

  /// Herhangi bir değişiklikten SONRA çağrılır: bugünün arşivini günceller.
  Future<void> refreshToday(DatabaseExecutor db, String today) async {
    final last = await _lastDay(db);
    // Saat dilimi farkı bir günlük geri gidişe yol açabilir; daha fazlası
    // tarih hatası sayılır ve mevcut arşiv korunur.
    final clockWentBack =
        last != null && today.compareTo(Day.addDays(last, -1)) < 0;
    if (clockWentBack) {
      await _insertLive(db, today, ConflictAlgorithm.ignore);
      return;
    }
    await _rebuild(db, today);
    if (last == null || today.compareTo(last) > 0) {
      await _setLastDay(db, today);
    }
  }

  Future<void> _rebuild(DatabaseExecutor db, String day) async {
    await db.delete('daily_snapshots', where: 'day = ?', whereArgs: [day]);
    await _insertLive(db, day, ConflictAlgorithm.replace);
  }

  Future<void> _insertLive(
    DatabaseExecutor db,
    String day,
    ConflictAlgorithm onConflict,
  ) async {
    for (final record in await _liveRecords(db, day)) {
      await _insert(db, day, record, onConflict);
    }
  }

  Future<List<Record>> _liveRecords(DatabaseExecutor db, String day) async {
    final rows = await db.query(
      'records',
      where:
          'deleted_at IS NULL AND ('
          "(status = 'open' AND kind IN ('fault','task')) OR "
          "(status = 'done' AND completed_date = ?))",
      whereArgs: [day],
    );
    return rows.map(Record.fromMap).toList();
  }

  static SnapshotSection? sectionFor(Record record) {
    if (record.isDone) {
      return record.kind == RecordKind.note
          ? SnapshotSection.noteDone
          : SnapshotSection.done;
    }
    return switch (record.kind) {
      RecordKind.fault => SnapshotSection.openFault,
      RecordKind.task => SnapshotSection.pending,
      // Açık kişisel notlar arşivlenmez.
      RecordKind.note => null,
    };
  }

  Future<void> _insert(
    DatabaseExecutor db,
    String day,
    Record record,
    ConflictAlgorithm onConflict,
  ) async {
    final section = sectionFor(record);
    if (section == null) return;
    await db.insert('daily_snapshots', {
      'day': day,
      'section': section.dbValue,
      'record_id': record.id,
      ..._content(record),
    }, conflictAlgorithm: onConflict);
  }

  Map<String, Object?> _content(Record record) => {
    'kind': record.kind.name,
    'title': record.title,
    'description': record.description,
    'location': record.location,
    'record_date': record.recordDate,
    'completed_date': record.completedDate,
    'photo_path': record.photo,
    'sort_order': record.sortOrder,
    'crest_status': record.crest?.dbValue,
  };

  /// Tamamlanmış bir kaydı tamamlandığı günün arşivine yazar (geçmiş tarihli
  /// iş girişi ve geri yükleme için).
  Future<void> putCompletion(DatabaseExecutor db, Record record) async {
    if (!record.isDone || record.completedDate == null) return;
    await _insert(db, record.completedDate!, record, ConflictAlgorithm.replace);
  }

  /// Tamamlanmış bir kayıt düzeltildiğinde yalnızca kendi tamamlanma
  /// girişini günceller. Açık olduğu günlerin kopyaları değişmez.
  Future<void> updateCompletion(DatabaseExecutor db, Record record) async {
    if (!record.isDone || record.completedDate == null) return;
    await db.update(
      'daily_snapshots',
      _content(record)..remove('sort_order'),
      where: 'record_id = ? AND day = ? AND section IN (?, ?)',
      whereArgs: [
        record.id,
        record.completedDate,
        SnapshotSection.done.dbValue,
        SnapshotSection.noteDone.dbValue,
      ],
    );
  }

  /// Kaydın oluşturulmasından önceki günlere elle (geçmiş tarihli) eklenmiş
  /// girişleri kaldırır. Gerçekten yaşanmış günlerin arşivine dokunmaz.
  Future<void> removeBackdated(DatabaseExecutor db, Record record) async {
    final createdDay = Day.key(DateTime.parse(record.createdAt));
    await db.delete(
      'daily_snapshots',
      where: 'record_id = ? AND day < ?',
      whereArgs: [record.id, createdDay],
    );
  }

  Future<String?> _lastDay(DatabaseExecutor db) async {
    final rows = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: [_lastDayKey],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> _setLastDay(DatabaseExecutor db, String day) => db.insert(
    'meta',
    {'key': _lastDayKey, 'value': day},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<DaySnapshot> read(DatabaseExecutor db, String day) async {
    final rows = await db.query(
      'daily_snapshots',
      where: 'day = ?',
      whereArgs: [day],
    );
    return _arrange(day, rows.map(SnapshotEntry.fromMap).toList());
  }

  /// Güncel kayıtlardan [today] gününün görünümü. Telefon tarihi hatalı
  /// ayarlanmış olsa bile bugünün ekranı ve raporu doğru kalır.
  Future<DaySnapshot> live(DatabaseExecutor db, String today) async {
    final entries = <SnapshotEntry>[];
    for (final record in await _liveRecords(db, today)) {
      final section = sectionFor(record);
      if (section == null) continue;
      entries.add(
        SnapshotEntry.fromMap({
          'day': today,
          'section': section.dbValue,
          'record_id': record.id,
          ..._content(record),
        }),
      );
    }
    return _arrange(today, entries);
  }

  /// Her bölüm kullanıcının belirlediği sıraya göre dizilir; ana ekran ile
  /// rapor aynı sırayı gösterir.
  DaySnapshot _arrange(String day, List<SnapshotEntry> entries) {
    entries.sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : b.recordId.compareTo(a.recordId);
    });
    return DaySnapshot(day, entries);
  }

  Future<List<ArchiveDay>> days(DatabaseExecutor db) async {
    final rows = await db.rawQuery('''
      SELECT day,
             SUM(section = 'open_fault') AS open_faults,
             SUM(section = 'done')       AS done,
             SUM(section = 'pending')    AS pending,
             SUM(section = 'note_done')  AS done_notes
      FROM daily_snapshots
      GROUP BY day
      ORDER BY day DESC
    ''');
    return [
      for (final row in rows)
        ArchiveDay(
          day: row['day']! as String,
          openFaults: row['open_faults']! as int,
          done: row['done']! as int,
          pending: row['pending']! as int,
          doneNotes: row['done_notes']! as int,
        ),
    ];
  }
}
