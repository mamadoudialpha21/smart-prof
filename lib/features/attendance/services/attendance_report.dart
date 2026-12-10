import '../../../core/utilities/dates.dart';
import '../../../core/utilities/school_periods.dart';
import '../../../core/utilities/text_utils.dart';
import '../../classrooms/models/classroom.dart';
import '../../students/models/student.dart';
import '../models/attendance.dart';
import 'attendance_stats.dart';

class ReportRow {
  const ReportRow(this.student, this.summary);

  final Student student;
  final AttendanceSummary summary;
}

/// Bilan des présences d'une classe sur une période.
class AttendanceReport {
  const AttendanceReport({
    required this.classroom,
    required this.range,
    required this.rows,
    required this.total,
    required this.callCount,
  });

  final Classroom classroom;
  final DateRange range;

  /// Un élève par ligne, par ordre alphabétique.
  final List<ReportRow> rows;
  final AttendanceSummary total;

  /// Nombre d'appels (date + séance) faits sur la période.
  final int callCount;

  /// Élèves ayant au moins [minAbsences] absences, les plus absents d'abord.
  List<ReportRow> frequentAbsentees({int minAbsences = 3}) {
    final result = rows
        .where((row) => row.summary.absences >= minAbsences)
        .toList();
    result.sort((a, b) {
      final byAbsences = b.summary.absences.compareTo(a.summary.absences);
      if (byAbsences != 0) return byAbsences;
      final byUnjustified = b.summary.absent.compareTo(a.summary.absent);
      if (byUnjustified != 0) return byUnjustified;
      return compareNatural(a.student.fullName, b.student.fullName);
    });
    return result;
  }
}

/// Construit le bilan à partir des élèves et des présences déjà lues.
///
/// Les élèves archivés ne figurent que s'ils ont des présences sur la période.
AttendanceReport buildAttendanceReport({
  required Classroom classroom,
  required DateRange range,
  required Iterable<Student> students,
  required Iterable<AttendanceRecord> records,
}) {
  final inRange = [
    for (final record in records)
      if (record.classroomId == classroom.id && range.contains(record.date))
        record,
  ];
  final byStudent = <int, List<AttendanceRecord>>{};
  for (final record in inRange) {
    byStudent.putIfAbsent(record.studentId, () => []).add(record);
  }
  final rows = [
    for (final student in students)
      if (student.classroomId == classroom.id &&
          (!student.isArchived || byStudent.containsKey(student.id)))
        ReportRow(
          student,
          AttendanceSummary.of(byStudent[student.id] ?? const []),
        ),
  ]..sort((a, b) => compareNatural(a.student.fullName, b.student.fullName));
  final calls = {for (final r in inRange) '${isoDate(r.date)}|${r.session}'};
  return AttendanceReport(
    classroom: classroom,
    range: range,
    rows: rows,
    total: AttendanceSummary.of(inRange),
    callCount: calls.length,
  );
}

/// Premiers jours des mois de l'année scolaire, dans l'ordre.
List<DateTime> monthsOfSchoolYear(SchoolPeriods periods) {
  final range = periods.year;
  final months = <DateTime>[];
  var month = DateTime(range.start.year, range.start.month);
  while (!month.isAfter(range.end)) {
    months.add(month);
    month = DateTime(month.year, month.month + 1);
  }
  return months;
}

DateRange monthRange(DateTime firstOfMonth) => DateRange(
  DateTime(firstOfMonth.year, firstOfMonth.month),
  DateTime(firstOfMonth.year, firstOfMonth.month + 1, 0),
);
