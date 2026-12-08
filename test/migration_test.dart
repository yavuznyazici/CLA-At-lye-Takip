import 'dart:io';

import 'package:atolye_gunluk/core/validators.dart';
import 'package:atolye_gunluk/data/app_database.dart';
import 'package:atolye_gunluk/data/records_repository.dart';
import 'package:atolye_gunluk/models/record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Uygulamanın 1. sürümündeki şema (Crest ve arşiv bayrağı yok).
const List<String> _v1Schema = [
  '''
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
    deleted_at     TEXT,
    status         TEXT    NOT NULL CHECK (status IN ('open','done')),
    photo_path     TEXT,
    sort_order     INTEGER NOT NULL DEFAULT 0
  )
  ''',
  'CREATE INDEX idx_records_list ON records (kind, status, deleted_at)',
  '''
  CREATE TABLE events (
    id        INTEGER PRIMARY KEY AUTOINCREMENT,
    record_id INTEGER NOT NULL,
    type      TEXT    NOT NULL,
    kind      TEXT    NOT NULL,
    label     TEXT    NOT NULL,
    at        TEXT    NOT NULL
  )
  ''',
  '''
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
    UNIQUE (day, record_id)
  )
  ''',
  'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
];

Future<int> _count(Database db, String table) async =>
    (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).first['n']! as int;

void main() {
  late Directory directory;
  late String path;

  setUp(() async {
    sqfliteFfiInit();
    directory = await Directory.systemTemp.createTemp('atolye_migration');
    path = p.join(directory.path, AppDatabase.fileName);
  });
  tearDown(() async => directory.delete(recursive: true));

  Future<void> createV1Database() async {
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          for (final sql in _v1Schema) {
            await db.execute(sql);
          }
        },
      ),
    );
    Map<String, Object?> row(
      String kind,
      String title,
      String description,
      String date, {
      String status = 'open',
      String? completed,
      int order = 0,
      String location = '',
    }) => {
      'kind': kind,
      'title': title,
      'description': description,
      'location': location,
      'record_date': date,
      'created_at': '${date}T08:00:00.000',
      'updated_at': '${date}T08:00:00.000',
      'completed_date': completed,
      'status': status,
      'sort_order': order,
    };
    // Eski sürümde arızalar kayıt tarihine göre (yeni önce) gösteriliyordu.
    await db.insert(
      'records',
      row('fault', 'ESKI1', 'a', '2026-11-20', location: 'Park A'),
    );
    await db.insert(
      'records',
      row('fault', 'YENI3', 'c', '2026-11-30', location: 'Park C'),
    );
    await db.insert(
      'records',
      row('fault', 'ORTA2', 'b', '2026-11-25', location: 'Park B'),
    );
    await db.insert('records', row('task', '', 'Yağ', '2026-11-28', order: 0));
    await db.insert('records', row('task', '', 'Fren', '2026-11-28', order: 1));
    await db.insert(
      'records',
      row(
        'task',
        '',
        'Bitti',
        '2026-11-29',
        status: 'done',
        completed: '2026-11-29',
      ),
    );
    await db.insert('records', row('note', 'Not', 'metin', '2026-11-27'));
    for (final (day, id, title, date) in [
      ('2026-11-30', 1, 'ESKI1', '2026-11-20'),
      ('2026-11-30', 3, 'ORTA2', '2026-11-25'),
      ('2026-11-30', 2, 'YENI3', '2026-11-30'),
    ]) {
      await db.insert('daily_snapshots', {
        'day': day,
        'section': 'open_fault',
        'record_id': id,
        'kind': 'fault',
        'title': title,
        'description': 'x',
        'location': 'Park',
        'record_date': date,
        'sort_order': 0,
      });
    }
    await db.insert('meta', {'key': 'last_snapshot_day', 'value': '2026-11-30'});
    await db.close();
  }

  Future<Database> openCurrent() =>
      AppDatabase.open(databaseFactoryFfi, path);

  test('yeni kurulumda tüm sütunlar oluşur', () async {
    final db = await openCurrent();
    for (final column in ['crest_status', 'archived', 'sort_order']) {
      expect(await AppDatabase.hasColumn(db, 'records', column), isTrue);
    }
    expect(await AppDatabase.hasColumn(db, 'daily_snapshots', 'crest_status'),
        isTrue);
    expect(await db.getVersion(), AppDatabase.version);
    await db.close();
  });

  test('eski sürümden yükseltmede kayıtlar korunur', () async {
    await createV1Database();
    final db = await openCurrent();
    expect(await db.getVersion(), 2);
    expect(await AppDatabase.hasColumn(db, 'records', 'crest_status'), isTrue);
    expect(await AppDatabase.hasColumn(db, 'records', 'archived'), isTrue);
    expect(await AppDatabase.hasColumn(db, 'records', 'completed_at'), isTrue);
    final done = await db.query('records', where: "status = 'done'");
    expect(done.single['completed_at'], isNotNull);
    expect(
      await AppDatabase.hasColumn(db, 'daily_snapshots', 'crest_status'),
      isTrue,
    );
    expect(await _count(db, 'records'), 7);
    expect(
      await _count(db, 'daily_snapshots'),
      3,
    );
    await db.close();
  });

  test('yükseltmeden sonra eski görünüm ve veriler aynen korunur', () async {
    await createV1Database();
    final db = await openCurrent();
    final repository = RecordsRepository(
      db,
      clock: () => DateTime(2026, 12, 1, 9),
    );
    await repository.sync();

    // Arızalar eskiden olduğu gibi: kayıt tarihine göre yeni önce.
    final faults = await repository.openFaults();
    expect([for (final f in faults) f.title], ['YENI3', 'ORTA2', 'ESKI1']);
    expect(faults.first.crest, isNull, reason: 'eski kayıtta Crest bilinmez');
    expect(faults.first.location, 'Park C');
    expect([for (final j in await repository.pendingJobs()) j.description], [
      'Yağ',
      'Fren',
    ]);
    expect((await repository.notes()).single.title, 'Not');

    // 29 Kasım'da tamamlanan iş artık arşivdedir ama silinmemiştir.
    expect(await repository.completedJobs(), isEmpty);
    final archived = await repository.find(6);
    expect(archived!.archived, isTrue);
    expect(archived.description, 'Bitti');

    // Geçmiş günün arşivi eski sırasını (en eski arıza üstte) korur.
    final past = await repository.snapshot('2026-11-30');
    expect([for (final f in past.openFaults) f.title], [
      'ESKI1',
      'ORTA2',
      'YENI3',
    ]);
    await repository.dispose();
  });

  test('eski kayıt düzenlenirken Crest seçilmesi zorunludur', () async {
    await createV1Database();
    final repository = RecordsRepository(
      await openCurrent(),
      clock: () => DateTime(2026, 12, 1, 9),
    );
    await repository.sync();
    final fault = (await repository.openFaults()).first;
    expect(
      () => repository.update(
        fault.id,
        title: fault.title,
        description: fault.description,
        location: fault.location,
        crest: null,
      ),
      throwsA(isA<ValidationException>()),
    );
    await repository.update(
      fault.id,
      title: fault.title,
      description: fault.description,
      location: fault.location,
      crest: CrestStatus.absent,
    );
    expect((await repository.find(fault.id))!.crest, CrestStatus.absent);
    await repository.dispose();
  });

  test('aynı geçiş tekrar çalıştırılınca sütun hatası oluşmaz', () async {
    await createV1Database();
    final db = await openCurrent();
    // Geçişi elle iki kez daha çalıştır.
    await AppDatabase.upgrade(db, 1, 2);
    await AppDatabase.upgrade(db, 1, 2);
    final info = await db.rawQuery('PRAGMA table_info(records)');
    final names = [for (final row in info) row['name']];
    expect(names.where((n) => n == 'crest_status'), hasLength(1));
    expect(names.where((n) => n == 'archived'), hasLength(1));
    await db.close();
  });

  test('tekrar çalıştırma kullanıcının elle yaptığı sırayı bozmaz', () async {
    await createV1Database();
    final db = await openCurrent();
    final repository = RecordsRepository(
      db,
      clock: () => DateTime(2026, 12, 1, 9),
    );
    await repository.sync();
    final before = await repository.openFaults();
    await repository.move(before.last.id, -1);
    final reordered = [for (final f in await repository.openFaults()) f.id];

    await AppDatabase.upgrade(db, 1, 2);
    expect([for (final f in await repository.openFaults()) f.id], reordered);
    await repository.dispose();
  });

  test('uygulama kapatılıp açılınca yükseltilmiş veriler durur', () async {
    await createV1Database();
    await (await openCurrent()).close();
    final db = await openCurrent();
    expect(await _count(db, 'records'), 7);
    await db.close();
  });
}
