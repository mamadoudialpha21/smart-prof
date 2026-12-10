import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/school_periods.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/attendance/services/attendance_history.dart';
import 'package:smart_prof/features/attendance/services/attendance_report.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/students/models/student.dart';

final _class = Classroom(
  id: 1,
  name: '7ème A',
  level: '7ème année',
  schoolYear: '2026-2027',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Student _s(int id, String last, {int classroom = 1, bool archived = false}) =>
    Student(
      id: id,
      matricule: 'M$id',
      lastName: last,
      firstName: 'X',
      sex: Sex.male,
      classroomId: classroom,
      archivedAt: archived ? DateTime(2026) : null,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

AttendanceRecord _r(
  int student,
  AttendanceStatus status, {
  int day = 1,
  int month = 12,
  int session = 1,
  int classroom = 1,
}) => AttendanceRecord(
  id: student * 10000 + month * 1000 + day * 10 + session,
  classroomId: classroom,
  studentId: student,
  date: DateTime(2026, month, day),
  session: session,
  status: status,
);

void main() {
  final december = monthRange(DateTime(2026, 12));

  test(
    'le bilan compte par élève, trie par nom et ignore les autres classes',
    () {
      final report = buildAttendanceReport(
        classroom: _class,
        range: december,
        students: [_s(1, 'SOW'), _s(2, 'BARRY'), _s(3, 'DIALLO', classroom: 2)],
        records: [
          _r(1, AttendanceStatus.absent),
          _r(1, AttendanceStatus.present, day: 2),
          _r(2, AttendanceStatus.late),
          _r(2, AttendanceStatus.present, day: 2),
          _r(3, AttendanceStatus.absent, classroom: 2),
        ],
      );
      expect(report.rows.map((r) => r.student.lastName), ['BARRY', 'SOW']);
      expect(report.total.total, 4);
      expect(report.callCount, 2);
      expect(report.rows.last.summary.absences, 1);
      expect(report.rows.first.summary.rate, 100);
    },
  );

  test('les présences hors période sont ignorées', () {
    final report = buildAttendanceReport(
      classroom: _class,
      range: december,
      students: [_s(1, 'SOW')],
      records: [
        _r(1, AttendanceStatus.absent, month: 11, day: 30),
        _r(1, AttendanceStatus.absent, month: 12, day: 31),
        _r(1, AttendanceStatus.absent, month: 1, day: 1),
      ],
    );
    expect(report.total.absent, 1);
    expect(report.rows.single.summary.rate, 0);
  });

  test('un élève sans appel n’a pas de taux (jamais 0 %)', () {
    final report = buildAttendanceReport(
      classroom: _class,
      range: december,
      students: [_s(1, 'SOW')],
      records: const [],
    );
    expect(report.rows.single.summary.rate, isNull);
    expect(report.callCount, 0);
  });

  test(
    'un élève archivé ne figure que s’il a des présences sur la période',
    () {
      final students = [_s(1, 'SOW'), _s(2, 'BARRY', archived: true)];
      final without = buildAttendanceReport(
        classroom: _class,
        range: december,
        students: students,
        records: const [],
      );
      expect(without.rows.map((r) => r.student.id), [1]);
      final withRecord = buildAttendanceReport(
        classroom: _class,
        range: december,
        students: students,
        records: [_r(2, AttendanceStatus.absent)],
      );
      expect(withRecord.rows.map((r) => r.student.id), [2, 1]);
    },
  );

  test('élèves souvent absents du bilan', () {
    final report = buildAttendanceReport(
      classroom: _class,
      range: december,
      students: [_s(1, 'SOW'), _s(2, 'BARRY'), _s(3, 'CAMARA')],
      records: [
        for (var d = 1; d <= 3; d++) _r(1, AttendanceStatus.absent, day: d),
        for (var d = 1; d <= 3; d++) _r(2, AttendanceStatus.excused, day: d),
        for (var d = 1; d <= 2; d++) _r(3, AttendanceStatus.absent, day: d),
      ],
    );
    final list = report.frequentAbsentees();
    expect(list.map((r) => r.student.id), [1, 2]);
    expect(report.frequentAbsentees(minAbsences: 2).length, 3);
  });

  test('mois de l’année scolaire et bornes de mois', () {
    final months = monthsOfSchoolYear(SchoolPeriods('2026-2027'));
    expect(months.first, DateTime(2026, 9));
    expect(months.last, DateTime(2027, 8));
    expect(months.length, 12);
    expect(monthRange(DateTime(2028, 2)).end, DateTime(2028, 2, 29));
    expect(monthRange(DateTime(2026, 12)).end, DateTime(2026, 12, 31));
  });

  test('regroupement par appel, du plus récent au plus ancien', () {
    final groups = groupCalls([
      _r(1, AttendanceStatus.absent, day: 1),
      _r(2, AttendanceStatus.present, day: 1),
      _r(1, AttendanceStatus.present, day: 3),
      _r(1, AttendanceStatus.late, day: 1, session: 2),
    ]);
    expect(groups.map((g) => (g.date.day, g.session)), [
      (3, 1),
      (1, 1),
      (1, 2),
    ]);
    expect(groups[1].records.length, 2);
    expect(groups[1].summary.absent, 1);
    expect(groups[1].exceptions.single.studentId, 1);
  });
}
