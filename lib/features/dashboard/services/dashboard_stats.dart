import '../../../core/utilities/dates.dart';
import '../../attendance/models/attendance.dart';
import '../../attendance/services/attendance_stats.dart' hide frequentAbsentees;
import '../../attendance/services/attendance_stats.dart'
    as stats
    show frequentAbsentees;
import '../../classrooms/models/classroom.dart';
import '../../students/models/student.dart';
import '../../students/services/student_list.dart';

/// Chiffres de l'accueil, calculés à partir de données déjà lues.
class DashboardStats {
  const DashboardStats({
    required this.classes,
    required this.counts,
    required this.today,
    required this.notCalledToday,
    required this.frequentAbsentees,
  });

  /// Seuil d'alerte : absences sur les [recentDays] derniers jours.
  static const recentDays = 30;
  static const alertAbsences = 3;

  final int classes;
  final StudentCounts counts;

  /// Présence du jour : chaque élève compte une seule fois.
  final AttendanceSummary today;

  /// Classes avec élèves dont l'appel du jour n'a pas été fait.
  final List<Classroom> notCalledToday;
  final List<StudentAttendance> frequentAbsentees;

  int get students => counts.total;

  factory DashboardStats.compute({
    required Iterable<Classroom> classrooms,
    required Iterable<Student> students,
    required Iterable<AttendanceRecord> recentRecords,
    required DateTime today,
  }) {
    final day = dateOnly(today);
    final classIds = {for (final c in classrooms) c.id};
    final active = [
      for (final s in students)
        if (!s.isArchived && classIds.contains(s.classroomId)) s,
    ];
    final activeIds = {for (final s in active) s.id};
    final mine = [
      for (final r in recentRecords)
        if (classIds.contains(r.classroomId) && activeIds.contains(r.studentId))
          r,
    ];
    final todayRecords = mine.where((r) => r.date == day).toList();
    final calledToday = {for (final r in todayRecords) r.classroomId};
    final withStudents = {for (final s in active) s.classroomId};
    // Pas de rappel le dimanche : en général, il n'y a pas cours.
    final schoolDay = day.weekday != DateTime.sunday;

    return DashboardStats(
      classes: classIds.length,
      counts: StudentCounts.of(active),
      today: AttendanceSummary.ofStatuses(
        dayStatusByStudent(todayRecords).values,
      ),
      notCalledToday: [
        if (schoolDay)
          for (final c in classrooms)
            if (withStudents.contains(c.id) && !calledToday.contains(c.id)) c,
      ],
      frequentAbsentees: stats
          .frequentAbsentees(mine, minAbsences: alertAbsences)
          .take(5)
          .toList(),
    );
  }
}
