import 'dart:async';

import 'package:sqflite_common/sqlite_api.dart';

import '../core/day.dart';
import '../core/validators.dart';
import '../models/record.dart';
import '../models/record_event.dart';
import '../models/snapshot.dart';
import 'snapshot_store.dart';

/// Ana ekrandaki dört liste. Sıralama (yukarı/aşağı taşıma) yalnızca kaydın
/// kendi listesinde yapılır; bir kayıt hiçbir zaman başka listeye geçmez.
enum ListGroup {
  openFaults("kind = 'fault' AND status = 'open' AND deleted_at IS NULL"),
  pending("kind = 'task' AND status = 'open' AND deleted_at IS NULL"),

  /// Bugün tamamlananlar. Önceki günlerde tamamlananlar arşivdedir.
  completed(
    "kind IN ('fault','task') AND status = 'done' AND deleted_at IS NULL "
    'AND archived = 0',
  ),
  notes("kind = 'note' AND deleted_at IS NULL");

  const ListGroup(this.where);

  final String where;

  static const String order = 'sort_order ASC, id DESC';

  /// Kaydın şu an bulunduğu liste; silinmiş veya arşivlenmiş kayıtlar için
  /// `null`.
  static ListGroup? of(Record record) {
    if (record.deletedAt != null) return null;
    if (record.kind == RecordKind.note) return notes;
    if (record.isDone) return record.archived ? null : completed;
    return record.kind == RecordKind.fault ? openFaults : pending;
  }
}

/// Tüm veri işlemlerinin tek giriş noktası. Arayüz kodu SQL görmez.
///
/// Her değişiklik tek bir veritabanı işlemi (transaction) içinde yapılır:
/// eksik günlerin arşivlenmesi, değişiklik, işlem geçmişi ve bugünün arşivi
/// ya birlikte kaydedilir ya da hiçbiri kaydedilmez.
class RecordsRepository {
  RecordsRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Database _db;
  final DateTime Function() _clock;
  static const SnapshotStore _snapshots = SnapshotStore();

  final StreamController<void> _changes = StreamController<void>.broadcast();
  String? _syncedDay;

  /// Veri her değiştiğinde olay yayınlar.
  Stream<void> get changes => _changes.stream;

  String get today => Day.key(_clock());

  String get _now => _clock().toIso8601String();

  // ---------------------------------------------------------------- Arşiv

  /// Günlük arşivi güncel hale getirir. Açılışta, uygulamaya dönüldüğünde ve
  /// gün değiştiğinde çağrılır.
  Future<void> sync() async {
    final day = today;
    await _db.transaction((txn) async {
      await _snapshots.rollOver(txn, day);
      await _refreshArchived(txn, day);
      await _snapshots.refreshToday(txn, day);
    });
    _syncedDay = day;
    _notify();
  }

  Future<void> syncIfDayChanged() async {
    if (_syncedDay != today) await sync();
  }

  Future<List<ArchiveDay>> archiveDays() async {
    await syncIfDayChanged();
    return _snapshots.days(_db);
  }

  /// Bir günün görünümü. Bugün için güncel kayıtlar, geçmiş günler için
  /// dondurulmuş arşiv okunur.
  Future<DaySnapshot> snapshot(String day) async {
    await syncIfDayChanged();
    return day == today ? _snapshots.live(_db, day) : _snapshots.read(_db, day);
  }

  /// Önceki günlerde tamamlanan kayıtları arşivlenmiş olarak işaretler.
  /// Kayıtlar silinmez; yalnızca aktif listeden çıkar.
  Future<void> _refreshArchived(DatabaseExecutor db, String day) =>
      db.rawUpdate(
        'UPDATE records SET archived = CASE WHEN status = ? AND '
        'completed_date IS NOT NULL AND completed_date < ? THEN 1 ELSE 0 END '
        'WHERE archived != CASE WHEN status = ? AND '
        'completed_date IS NOT NULL AND completed_date < ? THEN 1 ELSE 0 END',
        [RecordStatus.done.name, day, RecordStatus.done.name, day],
      );

  // ------------------------------------------------------------ Listeleme

  /// Açık arızalar; kullanıcının sırasıyla. Tamamlanana kadar listede kalır.
  Future<List<Record>> openFaults() => _group(ListGroup.openFaults);

  Future<List<Record>> pendingJobs() => _group(ListGroup.pending);

  /// Yalnızca bugün tamamlananlar. Öncekiler arşivdedir.
  Future<List<Record>> completedJobs() => _group(ListGroup.completed);

  Future<List<Record>> notes() => _group(ListGroup.notes);

  Future<List<Record>> _group(ListGroup group) async {
    await syncIfDayChanged();
    return _list(group.where, ListGroup.order);
  }

  /// Çöp kutusu: en son silinen en üstte.
  Future<List<Record>> deletedRecords() =>
      _list('deleted_at IS NOT NULL', 'deleted_at DESC, id DESC');

  Future<Record?> find(int id) async {
    final rows = await _db.query('records', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Record.fromMap(rows.first);
  }

  Future<List<RecordEvent>> events({int limit = 300}) async {
    final rows = await _db.query('events', orderBy: 'id DESC', limit: limit);
    return rows.map(RecordEvent.fromMap).toList();
  }

  /// Fotoğraf dosyası herhangi bir kayıt veya arşiv kopyası tarafından
  /// kullanılıyor mu?
  Future<bool> isPhotoReferenced(String photo) async {
    final rows = await _db.rawQuery(
      'SELECT 1 FROM records WHERE photo_path = ? '
      'UNION ALL SELECT 1 FROM daily_snapshots WHERE photo_path = ? LIMIT 1',
      [photo, photo],
    );
    return rows.isNotEmpty;
  }

  Future<List<Record>> _list(String where, String orderBy) async {
    final rows = await _db.query('records', where: where, orderBy: orderBy);
    return rows.map(Record.fromMap).toList();
  }

  // -------------------------------------------------------------- Ekleme

  Future<int> addFault({
    required String equipment,
    required String description,
    required String location,
    required CrestStatus? crest,
    String? recordDate,
    String? photo,
  }) async {
    _checkAll([
      Validators.equipment(equipment),
      Validators.faultDescription(description),
      Validators.location(location),
      Validators.crest(crest),
    ]);
    return _insert(
      kind: RecordKind.fault,
      title: equipment,
      description: description,
      location: location,
      crest: crest,
      recordDate: recordDate,
      photo: photo,
    );
  }

  Future<int> addPendingJob(String description) async {
    _check(Validators.jobDescription(description));
    return _insert(kind: RecordKind.task, description: description);
  }

  /// [completedDate] geçmiş bir gün olabilir; kayıt o günün arşivine eklenir.
  Future<int> addCompletedJob(
    String description, {
    String? completedDate,
  }) async {
    _check(Validators.jobDescription(description));
    final day = completedDate ?? today;
    if (day.compareTo(today) > 0) {
      throw ValidationException('TAMAMLANMA TARİHİ İLERİ BİR GÜN OLAMAZ!');
    }
    return _insert(
      kind: RecordKind.task,
      description: description,
      recordDate: day,
      completedDate: day,
    );
  }

  /// Not açıklaması zorunludur; başlık isteğe bağlıdır.
  Future<int> addNote({
    required String description,
    String title = '',
    String? photo,
  }) async {
    _check(Validators.noteDescription(description));
    return _insert(
      kind: RecordKind.note,
      title: title,
      description: description,
      photo: photo,
    );
  }

  Future<int> _insert({
    required RecordKind kind,
    String title = '',
    String description = '',
    String location = '',
    CrestStatus? crest,
    String? recordDate,
    String? completedDate,
    String? photo,
  }) => _write((txn) async {
    final done = completedDate != null;
    final group = switch (kind) {
      RecordKind.note => ListGroup.notes,
      _ when done => ListGroup.completed,
      RecordKind.fault => ListGroup.openFaults,
      RecordKind.task => ListGroup.pending,
    };
    // Bekleyen işler listenin sonuna, diğerleri en üste eklenir.
    final sortOrder = await _nextSortOrder(
      txn,
      group,
      atTop: group != ListGroup.pending,
    );
    final now = _now;
    final id = await txn.insert('records', {
      'kind': kind.name,
      'title': title.trim(),
      'description': description.trim(),
      'location': location.trim(),
      'record_date': recordDate ?? today,
      'created_at': now,
      'updated_at': now,
      'completed_date': completedDate,
      'completed_at': done ? _completionTime(completedDate) : null,
      'status': (done ? RecordStatus.done : RecordStatus.open).name,
      'photo_path': photo,
      'sort_order': sortOrder,
      'crest_status': crest?.dbValue,
    });
    final record = await _require(txn, id);
    if (done) await _snapshots.putCompletion(txn, record);
    await _log(txn, record, EventType.created);
    return id;
  });

  // --------------------------------------------------------- Değiştirme

  /// Mevcut kaydı günceller; yeni kayıt oluşturmaz, kimlik korunur.
  Future<void> update(
    int id, {
    required String title,
    required String description,
    String location = '',
    CrestStatus? crest,
    String? recordDate,
    String? photo,
  }) => _write((txn) async {
    final current = await _require(txn, id);
    switch (current.kind) {
      case RecordKind.fault:
        _checkAll([
          Validators.equipment(title),
          Validators.faultDescription(description),
          Validators.location(location),
          Validators.crest(crest),
        ]);
      case RecordKind.task:
        _check(Validators.jobDescription(description));
      case RecordKind.note:
        _check(Validators.noteDescription(description));
    }
    await _set(txn, id, {
      'title': title.trim(),
      'description': description.trim(),
      'location': location.trim(),
      'crest_status': current.kind == RecordKind.fault ? crest?.dbValue : null,
      'record_date': recordDate ?? current.recordDate,
      'photo_path': photo,
    });
    final updated = await _require(txn, id);
    await _snapshots.updateCompletion(txn, updated);
    await _log(txn, updated, EventType.updated);
  });

  /// Arızayı veya bekleyen işi bugün tamamlandı olarak işaretler. Kayıt
  /// "Tamamlanan İşler" listesinin en üstüne geçer; tarih ve saat otomatik
  /// kaydedilir.
  Future<void> complete(int id) => _write((txn) async {
    final current = await _require(txn, id);
    if (current.isDone || current.deletedAt != null) return;
    final values = <String, Object?>{
      'status': RecordStatus.done.name,
      'completed_date': today,
      'completed_at': _now,
    };
    if (current.kind != RecordKind.note) {
      values['sort_order'] = await _nextSortOrder(
        txn,
        ListGroup.completed,
        atTop: true,
      );
    }
    await _set(txn, id, values);
    await _log(txn, await _require(txn, id), EventType.completed);
  });

  /// Yanlışlıkla tamamlanan kaydı yeniden açar.
  Future<void> reopen(int id) => _write((txn) async {
    final current = await _require(txn, id);
    if (!current.isDone || current.deletedAt != null) return;
    await _snapshots.removeBackdated(txn, current);
    final values = <String, Object?>{
      'status': RecordStatus.open.name,
      'completed_date': null,
      'completed_at': null,
    };
    if (current.kind != RecordKind.note) {
      final fault = current.kind == RecordKind.fault;
      values['sort_order'] = await _nextSortOrder(
        txn,
        fault ? ListGroup.openFaults : ListGroup.pending,
        atTop: fault,
      );
    }
    await _set(txn, id, values);
    await _log(txn, await _require(txn, id), EventType.reopened);
  });

  /// Kayıt veritabanından silinmez, çöp kutusuna taşınır (silinme tarihi
  /// atanır) ve geri yüklenebilir. Geçmiş günlerin arşivi korunur.
  Future<void> delete(int id) => _write((txn) async {
    final current = await _require(txn, id);
    if (current.deletedAt != null) return;
    await _snapshots.removeBackdated(txn, current);
    await _set(txn, id, {'deleted_at': _now});
    await _log(txn, current, EventType.deleted);
  });

  /// Çöp kutusundaki kaydı eski kategorisine geri yükler.
  Future<void> restore(int id) => _write((txn) async {
    final current = await _require(txn, id);
    if (current.deletedAt == null) return;
    await _set(txn, id, {'deleted_at': null});
    final restored = await _require(txn, id);
    final createdDay = Day.key(DateTime.parse(restored.createdAt));
    final completed = restored.completedDate;
    if (completed != null && completed.compareTo(createdDay) < 0) {
      await _snapshots.putCompletion(txn, restored);
    }
    await _log(txn, restored, EventType.restored);
  });

  /// Çöp kutusundaki kaydı kalıcı olarak siler. Geri alınamaz; arayüz önce
  /// onay almalıdır. Geçmiş günlerin arşiv kopyaları korunur. Fotoğraf dosya
  /// adını döndürür (dosyayı silmek arayüz katmanının işidir).
  Future<String?> purge(int id) => _write((txn) async {
    final current = await _require(txn, id);
    if (current.deletedAt == null) {
      throw StateError('Yalnızca çöp kutusundaki kayıtlar kalıcı silinebilir');
    }
    await _log(txn, current, EventType.purged);
    await txn.delete('records', where: 'id = ?', whereArgs: [id]);
    return current.photo;
  });

  /// Kaydı kendi listesi içinde bir basamak yukarı ([delta] = -1) veya aşağı
  /// ([delta] = 1) taşır. Sıra veritabanına yazılır. Taşıma mümkün değilse
  /// (liste başı/sonu, silinmiş veya arşivlenmiş kayıt) `false` döner.
  Future<bool> move(int id, int delta) => _write((txn) async {
    final record = await _require(txn, id);
    final group = ListGroup.of(record);
    if (group == null) return false;
    final rows = await txn.query(
      'records',
      columns: ['id'],
      where: group.where,
      orderBy: ListGroup.order,
    );
    final ids = [for (final row in rows) row['id']! as int];
    final from = ids.indexOf(id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= ids.length) return false;
    ids.insert(to, ids.removeAt(from));
    await _renumber(txn, ids);
    return true;
  });

  /// Sürükleyerek yapılan sıralamayı kalıcı olarak kaydeder.
  Future<void> reorder(List<int> orderedIds) =>
      _write((txn) => _renumber(txn, orderedIds));

  // ------------------------------------------------------------ Yardımcı

  Future<void> _renumber(DatabaseExecutor db, List<int> orderedIds) async {
    for (var index = 0; index < orderedIds.length; index++) {
      await db.update(
        'records',
        {'sort_order': index},
        where: 'id = ?',
        whereArgs: [orderedIds[index]],
      );
    }
  }

  Future<T> _write<T>(Future<T> Function(Transaction txn) action) async {
    final day = today;
    final result = await _db.transaction((txn) async {
      await _snapshots.rollOver(txn, day);
      final value = await action(txn);
      await _refreshArchived(txn, day);
      await _snapshots.refreshToday(txn, day);
      return value;
    });
    _syncedDay = day;
    _notify();
    return result;
  }

  /// Bugün tamamlananlarda o an; geçmiş bir güne elle eklenenlerde o günün
  /// öğlesi (saat bilinmediği için).
  String _completionTime(String? day) =>
      day == null || day == today ? _now : '${day}T12:00:00.000';

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void _check(String? error) {
    if (error != null) throw ValidationException(error);
  }

  /// Tüm hataları birlikte bildirir; kullanıcı her şeyi tek seferde görür.
  void _checkAll(List<String?> errors) {
    final messages = errors.whereType<String>().toList();
    if (messages.isNotEmpty) {
      throw ValidationException(messages.join('\n'));
    }
  }

  /// Listenin en üstüne ([atTop]) veya en sonuna eklenecek sıra numarası.
  Future<int> _nextSortOrder(
    DatabaseExecutor db,
    ListGroup group, {
    required bool atTop,
  }) async {
    final rows = await db.rawQuery(
      atTop
          ? 'SELECT COALESCE(MIN(sort_order), 1) - 1 AS value FROM records '
                'WHERE ${group.where}'
          : 'SELECT COALESCE(MAX(sort_order), -1) + 1 AS value FROM records '
                'WHERE ${group.where}',
    );
    return rows.first['value']! as int;
  }

  Future<Record> _require(DatabaseExecutor db, int id) async {
    final rows = await db.query('records', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) throw StateError('Kayıt bulunamadı: $id');
    return Record.fromMap(rows.first);
  }

  Future<void> _set(DatabaseExecutor db, int id, Map<String, Object?> values) =>
      db.update(
        'records',
        {...values, 'updated_at': _now},
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<void> _log(DatabaseExecutor db, Record record, EventType type) =>
      db.insert('events', {
        'record_id': record.id,
        'type': type.name,
        'kind': record.kind.name,
        'label': record.label,
        'at': _now,
      });

  Future<void> dispose() async {
    await _changes.close();
    await _db.close();
  }
}
