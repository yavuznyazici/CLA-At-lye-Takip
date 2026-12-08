import 'record.dart';

enum EventType {
  created('Oluşturuldu'),
  updated('Düzenlendi'),
  completed('Tamamlandı'),
  reopened('Yeniden açıldı'),
  deleted('Silindi'),
  restored('Geri yüklendi'),
  purged('Kalıcı silindi');

  const EventType(this.label);

  final String label;
}

class RecordEvent {
  const RecordEvent({
    required this.recordId,
    required this.type,
    required this.kind,
    required this.label,
    required this.at,
  });

  factory RecordEvent.fromMap(Map<String, Object?> map) => RecordEvent(
    recordId: map['record_id']! as int,
    type: EventType.values.byName(map['type']! as String),
    kind: RecordKind.values.byName(map['kind']! as String),
    label: map['label']! as String,
    at: map['at']! as String,
  );

  final int recordId;
  final EventType type;
  final RecordKind kind;
  final String label;
  final String at;
}
