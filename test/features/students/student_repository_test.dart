import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:smart_prof/features/students/services/student_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/seed.dart';
import '../../support/test_database.dart';

Matcher _refused(String part) => throwsA(
  isA<AppException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  late Database db;
  late StudentRepository repository;
  late int classA;
  late int classB;
  final now = DateTime(2026, 12, 9, 8);

  setUp(() async {
    db = await openTestDatabase();
    repository = StudentRepository(db, clock: () => now);
    classA = (await seedClassroom(db)).id;
    classB = (await seedClassroom(db, name: '7ème B')).id;
  });

  tearDown(() async => db.close());

  StudentDraft draft({
    String last = 'diallo',
    String first = 'mamadou alpha',
    int? classroom,
    String? matricule,
    DateTime? birth,
    String? phone,
  }) => StudentDraft(
    lastName: last,
    firstName: first,
    sex: Sex.male,
    classroomId: classroom ?? classA,
    matricule: matricule,
    birthDate: birth,
    parentPhone: phone,
  );

  test(
    'ajoute un élève avec un matricule automatique et des noms nettoyés',
    () async {
      final student = await repository.create(draft());
      expect(student.lastName, 'DIALLO');
      expect(student.firstName, 'Mamadou Alpha');
      expect(student.fullName, 'DIALLO Mamadou Alpha');
      expect(student.matricule, 'MAT-2026-0001');
      expect(student.isArchived, isFalse);
      final second = await repository.create(
        draft(last: 'Barry', first: 'Aïssatou'),
      );
      expect(second.matricule, 'MAT-2026-0002');
    },
  );

  test(
    'le matricule est unique, même avec des majuscules ou espaces différents',
    () async {
      await repository.create(draft(matricule: 'ab-12'));
      await expectLater(
        repository.create(draft(last: 'Sow', matricule: ' AB-12 ')),
        _refused('matricule'),
      );
      expect((await repository.fetchAll()).length, 1);
    },
  );

  test(
    'un matricule manuel ne perturbe pas la numérotation automatique',
    () async {
      await repository.create(draft(matricule: 'MAT-2026-0007'));
      final next = await repository.create(draft(last: 'Sow'));
      expect(next.matricule, 'MAT-2026-0008');
    },
  );

  test(
    'modifie un élève et conserve son matricule si on le laisse vide',
    () async {
      final created = await repository.create(draft());
      final updated = await repository.update(
        created.id,
        draft(last: 'Diallo', first: 'Mamadou', phone: '+224 620 00 00 00'),
      );
      expect(updated.matricule, created.matricule);
      expect(updated.firstName, 'Mamadou');
      expect(updated.parentPhone, '+224 620 00 00 00');
      expect(updated.createdAt, created.createdAt);
    },
  );

  test(
    'refuse le matricule d’un autre élève lors d’une modification',
    () async {
      await repository.create(draft(matricule: 'A1'));
      final other = await repository.create(
        draft(last: 'Sow', matricule: 'A2'),
      );
      await expectLater(
        repository.update(other.id, draft(last: 'Sow', matricule: 'a1')),
        _refused('matricule'),
      );
      expect((await repository.find(other.id))!.matricule, 'A2');
    },
  );

  test('un changement de classe est ajouté à l’historique', () async {
    final student = await repository.create(draft());
    await repository.update(student.id, draft(classroom: classB));
    await repository.update(
      student.id,
      draft(classroom: classB, first: 'Mamadou'),
    );
    final history = await repository.history(student.id);
    expect(history.length, 2);
    expect(history[0].fromLabel, isNull);
    expect(history[0].toLabel, '7ème A (2026-2027)');
    expect(history[1].fromLabel, '7ème A (2026-2027)');
    expect(history[1].toLabel, '7ème B (2026-2027)');
  });

  test('archiver conserve l’élève, désarchiver le rend actif', () async {
    final student = await repository.create(draft());
    await repository.setArchived(student.id, archived: true);
    expect((await repository.find(student.id))!.isArchived, isTrue);
    expect((await repository.fetchAll()).length, 1);
    await repository.setArchived(student.id, archived: false);
    expect((await repository.find(student.id))!.isArchived, isFalse);
    await expectLater(
      repository.setArchived(9999, archived: true),
      _refused('n’existe plus'),
    );
  });

  test(
    'supprimer un élève retire aussi ses présences et son historique',
    () async {
      final student = await repository.create(draft());
      await db.insert('attendance_records', {
        'classroom_id': classA,
        'student_id': student.id,
        'date': '2026-12-09',
        'session': 1,
        'status': 'absent',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      expect((await repository.impact(student.id)).attendanceRecords, 1);
      expect((await repository.impact(student.id)).describe(), '1 présence');
      await repository.delete(student.id);
      expect(await db.query('attendance_records'), isEmpty);
      expect(await db.query('student_transfers'), isEmpty);
      await expectLater(
        repository.delete(student.id),
        _refused('n’existe plus'),
      );
    },
  );

  test(
    'supprimer une classe supprime ses élèves mais pas ceux des autres',
    () async {
      await repository.create(draft());
      await repository.create(draft(last: 'Sow', classroom: classB));
      await SqliteClassroomRepository(db).delete(classA);
      final left = await repository.fetchAll();
      expect(left.single.lastName, 'SOW');
    },
  );

  test('refuse les saisies invalides sans rien enregistrer', () async {
    final invalid = [
      draft(last: ' '),
      draft(first: ''),
      draft(matricule: 'AB CD*'),
      draft(birth: DateTime(2027, 1, 1)),
      draft(birth: DateTime(1950, 1, 1)),
      draft(phone: 'abc'),
      draft(classroom: 9999),
    ];
    for (final item in invalid) {
      await expectLater(repository.create(item), throwsA(isA<AppException>()));
    }
    expect(await repository.fetchAll(), isEmpty);
  });

  test('le texte saisi ne peut pas altérer la base', () async {
    final student = await repository.create(
      draft(last: "O'Brien'); DROP TABLE students; --"),
    );
    expect(student.lastName, contains('DROP TABLE'));
    expect((await repository.fetchAll()).length, 1);
  });
}
