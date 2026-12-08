import 'package:sqflite_common/sqlite_api.dart';

/// Veritabanı şeması.
///
/// Şema değiştiğinde [version] artırılmalı ve [upgrade] içine veri
/// silmeyen, tekrar çalıştırılabilen bir geçiş adımı eklenmelidir. Hiçbir
/// adım tablo silmez, veritabanını sıfırlamaz.
///
/// Alan eşlemesi (gereksinimdeki adlar → sütunlar):
/// * type → `kind` + `status` (fault / task+open = pending / done = completed
///   / note); [Record.typeName] bu dört değeri üretir
/// * created_at → `created_at` (+ `record_date`: kayıt günü); completed_at →
///   `completed_at` (+ `completed_date`: tamamlanma günü)
/// * deleted → `deleted_at` (boş değilse silinmiştir)
/// * photo_path, sort_order, crest_status, archived → aynı adlı sütunlar
class AppDatabase {
  const AppDatabase._();

  static const String fileName = 'atolye_gunluk.db';

  /// 1: ilk sürüm. 2: crest_status, archived, kategori içi sıralama.
  static const int version = 2;

  static Future<Database> open(DatabaseFactory factory, String path) =>
      factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: version,
          onCreate: create,
          onUpgrade: upgrade,
        ),
      );

  /// Yeni kurulum: tüm sütunlar baştan oluşturulur.
  static Future<void> create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE records (
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        kind           TEXT    NOT NULL CHECK (kind IN ('fault','task','note')),
        title          TEXT    NOT NULL DEFAULT '',
        description    TEXT    NOT NULL DEFAULT '',
        location       TEXT    NOT NULL DEFAULT '',
        record_date    TEXT    NOT NULL,
        created_at     TEXT    NOT NULL,
        updated_at     TEXT    NOT NULL,
        completed_date TEXT,
        completed_at   TEXT,
        deleted_at     TEXT,
        status         TEXT    NOT NULL CHECK (status IN ('open','done')),
        photo_path     TEXT,
        sort_order     INTEGER NOT NULL DEFAULT 0,
        crest_status   TEXT,
        archived       INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_records_list ON records (kind, status, deleted_at)',
    );

    await db.execute('''
      CREATE TABLE events (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        record_id INTEGER NOT NULL,
        type      TEXT    NOT NULL,
        kind      TEXT    NOT NULL,
        label     TEXT    NOT NULL,
        at        TEXT    NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_snapshots (
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        day            TEXT    NOT NULL,
        section        TEXT    NOT NULL
                       CHECK (section IN ('open_fault','done','pending','note_done')),
        record_id      INTEGER NOT NULL,
        kind           TEXT    NOT NULL,
        title          TEXT    NOT NULL,
        description    TEXT    NOT NULL,
        location       TEXT    NOT NULL,
        record_date    TEXT    NOT NULL,
        completed_date TEXT,
        photo_path     TEXT,
        sort_order     INTEGER NOT NULL,
        crest_status   TEXT,
        UNIQUE (day, record_id)
      )
    ''');

    await db.execute(
      'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    // Yeni kurulumda sıralama göçü gerekmez.
    await db.insert('meta', {'key': _sortMigrationKey, 'value': '1'});
  }

  /// Eski sürümden yükseltme. Mevcut kayıtlar korunur.
  static Future<void> upgrade(Database db, int from, int to) async {
    if (from < 2) await _migrateToV2(db);
  }

  static const String _sortMigrationKey = 'v2_sort_migrated';

  static Future<void> _migrateToV2(Database db) async {
    await addColumnIfMissing(db, 'records', 'crest_status', 'TEXT');
    await addColumnIfMissing(
      db,
      'records',
      'archived',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await addColumnIfMissing(db, 'records', 'completed_at', 'TEXT');
    await addColumnIfMissing(db, 'daily_snapshots', 'crest_status', 'TEXT');
    // Eski tamamlanan kayıtlara tamamlanma saati: tamamlandığı günde son
    // güncellenmişse o an, değilse o günün öğlesi.
    await db.execute(
      'UPDATE records SET completed_at = CASE '
      'WHEN substr(updated_at, 1, 10) = completed_date THEN updated_at '
      "ELSE completed_date || 'T12:00:00.000' END "
      'WHERE completed_date IS NOT NULL AND completed_at IS NULL',
    );
    await _migrateSortOrder(db);
  }

  /// Sütun yoksa ekler. Aynı geçiş ikinci kez çalışsa bile "duplicate column"
  /// hatası oluşmaz.
  static Future<void> addColumnIfMissing(
    DatabaseExecutor db,
    String table,
    String column,
    String definition,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (!exists) await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  static Future<bool> hasColumn(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    return info.any((row) => row['name'] == column);
  }

  /// Sürüm 1'de arızalar kayıt tarihine göre, notlar güncellenme zamanına
  /// göre sıralanıyordu ve sıra numarası kullanılmıyordu. Kullanıcının o
  /// günkü görünümü korunarak numaralar bir kez yazılır; kullanıcı daha sonra
  /// elle sıraladıysa üzerine yazılmaz.
  static Future<void> _migrateSortOrder(Database db) async {
    final done = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: [_sortMigrationKey],
    );
    if (done.isNotEmpty) return;

    Future<void> number(String sql) async {
      final rows = await db.rawQuery(sql);
      final batch = db.batch();
      for (var i = 0; i < rows.length; i++) {
        batch.update(
          'records',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [rows[i]['id']],
        );
      }
      await batch.commit(noResult: true);
    }

    await number(
      "SELECT id FROM records WHERE kind = 'fault' AND status = 'open' "
      'AND deleted_at IS NULL ORDER BY record_date DESC, id DESC',
    );
    await number(
      "SELECT id FROM records WHERE kind = 'note' AND deleted_at IS NULL "
      'ORDER BY status DESC, updated_at DESC, id DESC',
    );

    // Geçmiş günlerin arşivinde arızalar eskiden yeniden eskiye değil,
    // eskiden yeniye (en eski en üstte) gösteriliyordu; aynı görünüm korunur.
    final faults = await db.query(
      'daily_snapshots',
      columns: ['id', 'day'],
      where: "section = 'open_fault'",
      orderBy: 'day, record_date, record_id',
    );
    final batch = db.batch();
    String? currentDay;
    var rank = 0;
    for (final row in faults) {
      final day = row['day']! as String;
      if (day != currentDay) {
        currentDay = day;
        rank = 0;
      }
      batch.update(
        'daily_snapshots',
        {'sort_order': rank++},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);

    await db.insert('meta', {
      'key': _sortMigrationKey,
      'value': '1',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
}
