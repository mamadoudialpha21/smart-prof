import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/attendance/services/attendance_repository.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/seed.dart';
import '../../support/test_database.dart';

Matcher _refused(String part) => throwsA(
  isA<AppException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  late Database db;
  late AttendanceRepository repository;
  late int classA;
  late int classB;
  late Student aly;
  late Student bintou;
  late Student otherClass;
  final today = DateTime(2026, 12, 9, 10);
  final day = DateTime(2026, 12, 9);

  setUp(() async {
    db = await openTestDatabase();
    repository = AttendanceRepository(db, clock: () => today);
    classA = (await seedClassroom(db)).id;
    classB = (await seedClassroom(db, name: '7ème B')).id;
    aly = await seedStudent(db, classA, last: 'Barry', first: 'Aly');
    bintou = await seedStudent(
      db,
      classA,
      last: 'Camara',
      first: 'Bintou',
      sex: Sex.female,
    );
    otherClass = await seedStudent(db, classB, last: 'Sow', first: 'Omar');
  });

  tearDown(() async => db.close());

  AttendanceEntry entry(Student s, AttendanceStatus status, [String? reason]) =>
      AttendanceEntry(studentId: s.id, status: status, reason: reason);

  Future<void> call(
    List<AttendanceEntry> entries, {
    DateTime? date,
    int session = 1,
  }) => repository.saveCall(
    classroomId: classA,
    date: date ?? day,
    session: session,
    entries: entries,
  );

  test('enregistre un appel puis le relit', () async {
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.absent, '  Malade  '),
    ]);
    final saved = await repository.forCall(classA, day, 1);
    expect(saved.length, 2);
    final byStudent = {for (final r in saved) r.studentId: r};
    expect(byStudent[aly.id]!.status, AttendanceStatus.present);
    expect(byStudent[bintou.id]!.status, AttendanceStatus.absent);
    expect(byStudent[bintou.id]!.reason, 'Malade');
  });

  test('refaire le même appel met à jour sans créer de doublon', () async {
    await call([
      entry(aly, AttendanceStatus.absent, 'Voyage'),
      entry(bintou, AttendanceStatus.present),
    ]);
    await call([
      entry(aly, AttendanceStatus.late),
      entry(bintou, AttendanceStatus.present),
    ]);
    final saved = await repository.forCall(classA, day, 1);
    expect(saved.length, 2);
    expect(
      saved.firstWhere((r) => r.studentId == aly.id).status,
      AttendanceStatus.late,
    );
    expect(await db.query('attendance_records'), hasLength(2));
  });

  test('un motif disparaît quand l’élève redevient présent', () async {
    await call([
      entry(aly, AttendanceStatus.absent, 'Voyage'),
      entry(bintou, AttendanceStatus.present),
    ]);
    await call([
      entry(aly, AttendanceStatus.present, 'Voyage'),
      entry(bintou, AttendanceStatus.present),
    ]);
    final saved = await repository.forCall(classA, day, 1);
    expect(saved.every((r) => r.reason == null), isTrue);
  });

  test('deux séances le même jour sont deux appels distincts', () async {
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.present),
    ]);
    await call([
      entry(aly, AttendanceStatus.absent),
      entry(bintou, AttendanceStatus.present),
    ], session: 2);
    expect(await repository.forCall(classA, day, 1), hasLength(2));
    expect(await repository.forCall(classA, day, 2), hasLength(2));
    expect(await db.query('attendance_records'), hasLength(4));
  });

  test('la base refuse elle-même un doublon', () async {
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.present),
    ]);
    await expectLater(
      db.insert('attendance_records', {
        'classroom_id': classA,
        'student_id': aly.id,
        'date': '2026-12-09',
        'session': 1,
        'status': 'absent',
        'created_at': 'x',
        'updated_at': 'x',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('refuse une date future, une mauvaise séance, un appel vide', () async {
    final entries = [entry(aly, AttendanceStatus.present)];
    await expectLater(
      call(entries, date: DateTime(2026, 12, 10)),
      _refused('à venir'),
    );
    await expectLater(call(entries, session: 0), _refused('séance'));
    await expectLater(call(entries, session: 11), _refused('séance'));
    await expectLater(call([]), _refused('aucun élève'));
    await expectLater(
      call([
        entry(aly, AttendanceStatus.present),
        entry(aly, AttendanceStatus.absent),
      ]),
      _refused('deux fois'),
    );
    expect(await db.query('attendance_records'), isEmpty);
  });

  test('refuse un élève d’une autre classe, sans rien enregistrer', () async {
    await expectLater(
      call([
        entry(aly, AttendanceStatus.absent),
        entry(otherClass, AttendanceStatus.present),
      ]),
      _refused('n’appartient pas'),
    );
    expect(await db.query('attendance_records'), isEmpty);
  });

  test('l’historique se filtre par classe, élève, dates et statut', () async {
    await call([
      entry(aly, AttendanceStatus.absent),
      entry(bintou, AttendanceStatus.late),
    ]);
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.excused, 'Deuil'),
    ], date: DateTime(2026, 12, 7));
    expect(await repository.query(const AttendanceFilter()), hasLength(4));
    expect(
      await repository.query(AttendanceFilter(classroomId: classB)),
      isEmpty,
    );
    expect(
      await repository.query(AttendanceFilter(studentId: aly.id)),
      hasLength(2),
    );
    expect(
      await repository.query(AttendanceFilter(from: DateTime(2026, 12, 8))),
      hasLength(2),
    );
    expect(
      await repository.query(AttendanceFilter(to: DateTime(2026, 12, 8))),
      hasLength(2),
    );
    final absences = await repository.query(
      const AttendanceFilter(
        statuses: {AttendanceStatus.absent, AttendanceStatus.excused},
      ),
    );
    expect(absences.map((r) => r.status).toSet(), {
      AttendanceStatus.absent,
      AttendanceStatus.excused,
    });
    final all = await repository.query(const AttendanceFilter());
    expect(all.first.date, day, reason: 'du plus récent au plus ancien');
  });

  test('deleteCall retire uniquement l’appel demandé', () async {
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.present),
    ]);
    await call([
      entry(aly, AttendanceStatus.present),
      entry(bintou, AttendanceStatus.present),
    ], session: 2);
    await repository.deleteCall(classA, day, 1);
    expect(await repository.forCall(classA, day, 1), isEmpty);
    expect(await repository.forCall(classA, day, 2), hasLength(2));
  });

  test('l’archivage d’un élève conserve ses présences', () async {
    await call([
      entry(aly, AttendanceStatus.absent),
      entry(bintou, AttendanceStatus.present),
    ]);
    await db.update(
      'students',
      {'archived_at': today.toIso8601String()},
      where: 'id = ?',
      whereArgs: [aly.id],
    );
    expect(
      await repository.query(AttendanceFilter(studentId: aly.id)),
      hasLength(1),
    );
  });
}
