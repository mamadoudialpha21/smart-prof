import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/attendance/services/attendance_stats.dart';

AttendanceRecord _r(
  int student,
  AttendanceStatus status, {
  int session = 1,
  int day = 1,
}) => AttendanceRecord(
  id: student * 1000 + day * 10 + session,
  classroomId: 1,
  studentId: student,
  date: DateTime(2026, 12, day),
  session: session,
  status: status,
);

void main() {
  test('taux de présence : les retards comptent comme présents', () {
    final summary = AttendanceSummary.of([
      _r(1, AttendanceStatus.present),
      _r(2, AttendanceStatus.late),
      _r(3, AttendanceStatus.absent),
      _r(4, AttendanceStatus.excused),
    ]);
    expect(summary.total, 4);
    expect(summary.attended, 2);
    expect(summary.absences, 2);
    expect(summary.rate, 50);
  });

  test('aucun appel : pas de taux (jamais 0 %)', () {
    expect(const AttendanceSummary().rate, isNull);
    expect(AttendanceSummary.of(const []).total, 0);
  });

  test(
    'élèves souvent absents : tri par absences, puis non justifiées, puis taux',
    () {
      final records = [
        for (var d = 1; d <= 4; d++) _r(1, AttendanceStatus.absent, day: d),
        for (var d = 1; d <= 2; d++) _r(2, AttendanceStatus.absent, day: d),
        for (var d = 3; d <= 4; d++) _r(2, AttendanceStatus.present, day: d),
        for (var d = 1; d <= 2; d++) _r(3, AttendanceStatus.excused, day: d),
        _r(3, AttendanceStatus.present, day: 3),
        _r(3, AttendanceStatus.present, day: 4),
        _r(3, AttendanceStatus.present, day: 5),
        _r(4, AttendanceStatus.present),
      ];
      final ranking = frequentAbsentees(records);
      expect(ranking.map((e) => e.studentId), [1, 2, 3]);
      expect(
        frequentAbsentees(records, minAbsences: 3).map((e) => e.studentId),
        [1],
      );
      expect(frequentAbsentees(const []), isEmpty);
    },
  );

  test(
    'statut du jour : le pire statut l’emporte, un élève n’est compté qu’une fois',
    () {
      final status = dayStatusByStudent([
        _r(1, AttendanceStatus.present, session: 1),
        _r(1, AttendanceStatus.absent, session: 2),
        _r(2, AttendanceStatus.present, session: 1),
        _r(2, AttendanceStatus.late, session: 2),
        _r(3, AttendanceStatus.present),
        _r(4, AttendanceStatus.excused, session: 1),
        _r(4, AttendanceStatus.absent, session: 2),
      ]);
      expect(status[1], AttendanceStatus.absent);
      expect(status[2], AttendanceStatus.late);
      expect(status[3], AttendanceStatus.present);
      expect(status[4], AttendanceStatus.absent);
      expect(status.length, 4);
    },
  );
}
