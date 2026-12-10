import '../../../core/utilities/dates.dart';
import '../models/attendance.dart';
import 'attendance_stats.dart';

/// Un appel : une classe, une date, une séance.
class CallGroup {
  const CallGroup({
    required this.classroomId,
    required this.date,
    required this.session,
    required this.records,
  });

  final int classroomId;
  final DateTime date;
  final int session;
  final List<AttendanceRecord> records;

  AttendanceSummary get summary => AttendanceSummary.of(records);

  /// Élèves qui n'étaient pas présents ou qui étaient en retard.
  List<AttendanceRecord> get exceptions =>
      records.where((r) => r.status != AttendanceStatus.present).toList();
}

/// Regroupe les lignes par appel, du plus récent au plus ancien.
List<CallGroup> groupCalls(Iterable<AttendanceRecord> records) {
  final groups = <String, List<AttendanceRecord>>{};
  for (final record in records) {
    final key =
        '${isoDate(record.date)}|${record.classroomId}|${record.session}';
    groups.putIfAbsent(key, () => []).add(record);
  }
  final result = [
    for (final list in groups.values)
      CallGroup(
        classroomId: list.first.classroomId,
        date: list.first.date,
        session: list.first.session,
        records: list,
      ),
  ];
  result.sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final byClass = a.classroomId.compareTo(b.classroomId);
    return byClass != 0 ? byClass : a.session.compareTo(b.session);
  });
  return result;
}
