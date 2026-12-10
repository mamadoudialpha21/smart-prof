import '../models/attendance.dart';

/// Totaux d'un ensemble de lignes d'appel.
class AttendanceSummary {
  const AttendanceSummary({
    this.present = 0,
    this.absent = 0,
    this.late = 0,
    this.excused = 0,
  });

  factory AttendanceSummary.of(Iterable<AttendanceRecord> records) =>
      AttendanceSummary.ofStatuses(records.map((record) => record.status));

  factory AttendanceSummary.ofStatuses(Iterable<AttendanceStatus> statuses) {
    var present = 0;
    var absent = 0;
    var late = 0;
    var excused = 0;
    for (final status in statuses) {
      switch (status) {
        case AttendanceStatus.present:
          present++;
        case AttendanceStatus.absent:
          absent++;
        case AttendanceStatus.late:
          late++;
        case AttendanceStatus.excused:
          excused++;
      }
    }
    return AttendanceSummary(
      present: present,
      absent: absent,
      late: late,
      excused: excused,
    );
  }

  final int present;
  final int absent;
  final int late;
  final int excused;

  int get total => present + absent + late + excused;

  /// Absences, justifiées ou non.
  int get absences => absent + excused;

  /// Élèves présents, retards compris.
  int get attended => present + late;

  /// Taux de présence en pourcentage (les retards comptent comme présents),
  /// ou `null` s'il n'y a aucun appel.
  double? get rate => total == 0 ? null : attended * 100 / total;
}

/// Bilan d'un élève.
class StudentAttendance {
  const StudentAttendance(this.studentId, this.summary);

  final int studentId;
  final AttendanceSummary summary;
}

/// Élèves ayant au moins [minAbsences] absences, les plus absents d'abord
/// (puis ceux qui ont le plus d'absences non justifiées, puis le taux de
/// présence le plus bas).
List<StudentAttendance> frequentAbsentees(
  Iterable<AttendanceRecord> records, {
  int minAbsences = 1,
}) {
  final byStudent = <int, List<AttendanceRecord>>{};
  for (final record in records) {
    byStudent.putIfAbsent(record.studentId, () => []).add(record);
  }
  final result = [
    for (final entry in byStudent.entries)
      StudentAttendance(entry.key, AttendanceSummary.of(entry.value)),
  ].where((item) => item.summary.absences >= minAbsences).toList();
  result.sort((a, b) {
    final byAbsences = b.summary.absences.compareTo(a.summary.absences);
    if (byAbsences != 0) return byAbsences;
    final byUnjustified = b.summary.absent.compareTo(a.summary.absent);
    if (byUnjustified != 0) return byUnjustified;
    final byRate = (a.summary.rate ?? 100).compareTo(b.summary.rate ?? 100);
    return byRate != 0 ? byRate : a.studentId.compareTo(b.studentId);
  });
  return result;
}

/// Pire statut de la journée par élève : absence, puis retard, puis présence.
/// Sert à compter « présents aujourd'hui » sans compter deux fois un élève
/// qui a plusieurs séances.
Map<int, AttendanceStatus> dayStatusByStudent(
  Iterable<AttendanceRecord> records,
) {
  int severity(AttendanceStatus status) => switch (status) {
    AttendanceStatus.absent => 3,
    AttendanceStatus.excused => 3,
    AttendanceStatus.late => 2,
    AttendanceStatus.present => 1,
  };
  final worst = <int, AttendanceStatus>{};
  for (final record in records) {
    final current = worst[record.studentId];
    if (current == null || severity(record.status) > severity(current)) {
      worst[record.studentId] = record.status;
    } else if (severity(record.status) == severity(current) &&
        record.status == AttendanceStatus.absent) {
      worst[record.studentId] = AttendanceStatus.absent;
    }
  }
  return worst;
}
