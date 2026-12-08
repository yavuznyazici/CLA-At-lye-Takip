/// Kayıt türü. Tamamlanma durumu [RecordStatus] ile ayrıca tutulur:
/// "bekleyen iş" = açık [task], "tamamlanan iş" = tamamlanmış [task] veya
/// [fault].
enum RecordKind { fault, task, note }

enum RecordStatus { open, done }

/// Arızada Crest bilgisi. Eski sürümden gelen kayıtlarda bilinmeyebilir
/// (`null`); düzenlenirken seçilmesi zorunludur.
enum CrestStatus {
  present('var', 'Crest Var'),
  absent('yok', 'Crest Yok');

  const CrestStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static CrestStatus? fromDb(String? value) {
    for (final status in values) {
      if (status.dbValue == value) return status;
    }
    return null;
  }
}

class Record {
  const Record({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.location,
    required this.recordDate,
    required this.createdAt,
    required this.updatedAt,
    required this.completedDate,
    required this.completedAt,
    required this.deletedAt,
    required this.status,
    required this.photo,
    required this.sortOrder,
    required this.crest,
    required this.archived,
  });

  factory Record.fromMap(Map<String, Object?> map) => Record(
    id: map['id']! as int,
    kind: RecordKind.values.byName(map['kind']! as String),
    title: map['title']! as String,
    description: map['description']! as String,
    location: map['location']! as String,
    recordDate: map['record_date']! as String,
    createdAt: map['created_at']! as String,
    updatedAt: map['updated_at']! as String,
    completedDate: map['completed_date'] as String?,
    completedAt: map['completed_at'] as String?,
    deletedAt: map['deleted_at'] as String?,
    status: RecordStatus.values.byName(map['status']! as String),
    photo: map['photo_path'] as String?,
    sortOrder: map['sort_order']! as int,
    crest: CrestStatus.fromDb(map['crest_status'] as String?),
    archived: (map['archived'] as int? ?? 0) == 1,
  );

  final int id;
  final RecordKind kind;

  /// Arızada ekipman adı, notta not başlığı. İşlerde boştur.
  final String title;
  final String description;
  final String location;

  /// Kayıt günü (`yyyy-MM-dd`).
  final String recordDate;
  final String createdAt;
  final String updatedAt;
  final String? completedDate;

  /// Tamamlanma tarihi ve saati (ISO 8601).
  final String? completedAt;
  final String? deletedAt;
  final RecordStatus status;

  /// Uygulamanın fotoğraf klasöründeki dosya adı.
  final String? photo;
  final int sortOrder;

  /// Yalnızca arızalarda anlamlıdır.
  final CrestStatus? crest;

  /// Önceki günlerde tamamlanmış kayıtlar arşive taşınır (`true`).
  final bool archived;

  /// Veritabanı belgesindeki tür: fault, pending, completed, note.
  String get typeName => kind == RecordKind.note
      ? 'note'
      : isDone
      ? 'completed'
      : kind == RecordKind.fault
      ? 'fault'
      : 'pending';

  bool get isDone => status == RecordStatus.done;

  /// Tek satırlık tanım (işlem geçmişi ve onay pencereleri için).
  String get label => title.isNotEmpty ? title : description;
}
