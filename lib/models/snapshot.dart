import 'record.dart';

enum SnapshotSection {
  openFault('open_fault'),
  done('done'),
  pending('pending'),
  noteDone('note_done');

  const SnapshotSection(this.dbValue);

  final String dbValue;

  static SnapshotSection fromDb(String value) =>
      values.firstWhere((section) => section.dbValue == value);
}

/// Bir kaydın belirli bir güne ait kopyası. Kayıt sonradan değişse bile
/// geçmiş günlerdeki kopya korunur.
class SnapshotEntry {
  const SnapshotEntry({
    required this.day,
    required this.section,
    required this.recordId,
    required this.kind,
    required this.title,
    required this.description,
    required this.location,
    required this.recordDate,
    required this.completedDate,
    required this.photo,
    required this.sortOrder,
    required this.crest,
  });

  factory SnapshotEntry.fromMap(Map<String, Object?> map) => SnapshotEntry(
    day: map['day']! as String,
    section: SnapshotSection.fromDb(map['section']! as String),
    recordId: map['record_id']! as int,
    kind: RecordKind.values.byName(map['kind']! as String),
    title: map['title']! as String,
    description: map['description']! as String,
    location: map['location']! as String,
    recordDate: map['record_date']! as String,
    completedDate: map['completed_date'] as String?,
    photo: map['photo_path'] as String?,
    sortOrder: map['sort_order']! as int,
    crest: CrestStatus.fromDb(map['crest_status'] as String?),
  );

  final String day;
  final SnapshotSection section;
  final int recordId;
  final RecordKind kind;
  final String title;
  final String description;
  final String location;
  final String recordDate;
  final String? completedDate;
  final String? photo;
  final int sortOrder;
  final CrestStatus? crest;
}

class DaySnapshot {
  const DaySnapshot(this.day, this.entries);

  final String day;
  final List<SnapshotEntry> entries;

  List<SnapshotEntry> section(SnapshotSection section) =>
      entries.where((entry) => entry.section == section).toList();

  List<SnapshotEntry> get openFaults => section(SnapshotSection.openFault);
  List<SnapshotEntry> get done => section(SnapshotSection.done);
  List<SnapshotEntry> get pending => section(SnapshotSection.pending);
  List<SnapshotEntry> get doneNotes => section(SnapshotSection.noteDone);
}

class ArchiveDay {
  const ArchiveDay({
    required this.day,
    required this.openFaults,
    required this.done,
    required this.pending,
    required this.doneNotes,
  });

  final String day;
  final int openFaults;
  final int done;
  final int pending;
  final int doneNotes;
}
