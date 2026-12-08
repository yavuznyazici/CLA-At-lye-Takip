import '../core/day.dart';
import '../models/record.dart';
import '../models/snapshot.dart';

class ReportFault {
  const ReportFault({
    required this.equipment,
    required this.location,
    required this.date,
    required this.crest,
    required this.description,
  });

  final String equipment;
  final String location;

  /// `05.12.2026`
  final String date;

  /// Eski kayıtlarda bilinmeyebilir.
  final CrestStatus? crest;
  final String description;

  /// `Park Alanı A · 05.12.2026 · Crest Var`
  String get meta => [
    if (location.isNotEmpty) location,
    date,
    if (crest != null) crest!.label,
  ].join(' · ');
}

/// Günlük rapora girecek veriler. Yalnızca üç bölümü okur; kişisel notlar
/// bu sınıfa hiçbir şekilde aktarılmaz.
class ReportData {
  const ReportData({
    required this.day,
    required this.faults,
    required this.done,
    required this.pending,
  });

  factory ReportData.fromSnapshot(DaySnapshot snapshot) {
    bool notPersonal(SnapshotEntry entry) => entry.kind != RecordKind.note;
    return ReportData(
      day: snapshot.day,
      faults: [
        for (final e in snapshot.openFaults.where(notPersonal))
          ReportFault(
            equipment: e.title,
            location: e.location,
            date: Day.format(e.recordDate),
            crest: e.crest,
            description: e.description,
          ),
      ],
      done: [for (final e in snapshot.done.where(notPersonal)) jobLine(e)],
      pending: [
        for (final e in snapshot.pending.where(notPersonal)) jobLine(e),
      ],
    );
  }

  final String day;
  final List<ReportFault> faults;
  final List<String> done;
  final List<String> pending;
}

/// `Park Alanı A · 05.12.2026`
String faultMeta(String location, String recordDate) =>
    [if (location.isNotEmpty) location, Day.format(recordDate)].join(' · ');

/// Tamamlanan arızalarda ekipman adı da yazılır.
String jobLine(SnapshotEntry entry) => entry.title.isEmpty
    ? entry.description
    : '${entry.title}: ${entry.description}';
