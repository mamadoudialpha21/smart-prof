import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/dashboard/services/dashboard_stats.dart';
import 'package:smart_prof/features/students/models/student.dart';

Classroom _c(int id) => Classroom(
  id: id,
  name: 'Classe $id',
  level: '7ème année',
  schoolYear: '2026-2027',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Student _s(
  int id,
  int classroom, {
  Sex sex = Sex.male,
  bool archived = false,
}) => Student(
  id: id,
  matricule: 'M$id',
  lastName: 'N$id',
  firstName: 'P',
  sex: sex,
  classroomId: classroom,
  archivedAt: archived ? DateTime(2026) : null,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

AttendanceRecord _r(
  int student,
  int classroom,
  AttendanceStatus status, {
  required DateTime date,
  int session = 1,
}) => AttendanceRecord(
  id: student * 100000 + date.day * 100 + date.month * 10 + session,
  classroomId: classroom,
  studentId: student,
  date: date,
  session: session,
  status: status,
);

void main() {
  final wednesday = DateTime(2026, 12, 9);

  test(
    'effectifs : seuls les élèves actifs des classes de l’année comptent',
    () {
      final stats = DashboardStats.compute(
        classrooms: [_c(1)],
        students: [
          _s(1, 1),
          _s(2, 1, sex: Sex.female),
          _s(3, 1, archived: true),
          _s(4, 2),
        ],
        recentRecords: const [],
        today: wednesday,
      );
      expect(stats.classes, 1);
      expect(
        (stats.counts.boys, stats.counts.girls, stats.students),
        (1, 1, 2),
      );
    },
  );

  test(
    'présence du jour : un élève compte une seule fois, le pire statut gagne',
    () {
      final stats = DashboardStats.compute(
        classrooms: [_c(1)],
        students: [_s(1, 1), _s(2, 1), _s(3, 1)],
        recentRecords: [
          _r(1, 1, AttendanceStatus.present, date: wednesday),
          _r(1, 1, AttendanceStatus.absent, date: wednesday, session: 2),
          _r(2, 1, AttendanceStatus.present, date: wednesday),
          _r(3, 1, AttendanceStatus.absent, date: DateTime(2026, 12, 8)),
        ],
        today: wednesday,
      );
      expect(stats.today.total, 2);
      expect(stats.today.absent, 1);
      expect(stats.today.present, 1);
      expect(stats.today.rate, 50);
    },
  );

  test('classes dont l’appel du jour manque (pas de rappel le dimanche)', () {
    List<int> missing(DateTime day, List<AttendanceRecord> records) =>
        DashboardStats.compute(
          classrooms: [_c(1), _c(2), _c(3)],
          students: [_s(1, 1), _s(2, 2)],
          recentRecords: records,
          today: day,
        ).notCalledToday.map((c) => c.id).toList();

    final called = [_r(1, 1, AttendanceStatus.present, date: wednesday)];
    expect(missing(wednesday, called), [2], reason: 'la classe 3 est vide');
    expect(missing(wednesday, const []), [1, 2]);
    expect(missing(DateTime(2026, 12, 13), const []), isEmpty);
  });

  test('alerte : au moins 3 absences récentes, 5 élèves au plus', () {
    final records = [
      for (var d = 1; d <= 3; d++)
        _r(1, 1, AttendanceStatus.absent, date: DateTime(2026, 12, d)),
      for (var d = 1; d <= 2; d++)
        _r(2, 1, AttendanceStatus.absent, date: DateTime(2026, 12, d)),
    ];
    final stats = DashboardStats.compute(
      classrooms: [_c(1)],
      students: [_s(1, 1), _s(2, 1)],
      recentRecords: records,
      today: wednesday,
    );
    expect(stats.frequentAbsentees.map((e) => e.studentId), [1]);
  });
}
