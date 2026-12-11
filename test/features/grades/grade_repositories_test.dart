import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/features/classrooms/services/classroom_repository.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:smart_prof/features/grades/models/evaluation.dart';
import 'package:smart_prof/features/grades/models/grade.dart';
import 'package:smart_prof/features/grades/models/subject.dart';
import 'package:smart_prof/features/grades/services/evaluation_repository.dart';
import 'package:smart_prof/features/grades/services/grade_repository.dart';
import 'package:smart_prof/features/grades/services/subject_repository.dart';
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
  late SubjectRepository subjects;
  late EvaluationRepository evaluations;
  late GradeRepository grades;
  late int classA;
  late int classB;
  late Student aly;
  late Student bintou;
  late Student outsider;

  setUp(() async {
    db = await openTestDatabase();
    subjects = SubjectRepository(db);
    evaluations = EvaluationRepository(db);
    grades = GradeRepository(db);
    classA = (await seedClassroom(db)).id;
    classB = (await seedClassroom(db, name: '7ème B')).id;
    aly = await seedStudent(db, classA, last: 'Barry', first: 'Aly');
    bintou = await seedStudent(db, classA, last: 'Camara', first: 'Bintou');
    outsider = await seedStudent(db, classB, last: 'Sow', first: 'Omar');
  });

  tearDown(() async => db.close());

  Future<Subject> subject({
    int? classroom,
    String name = 'Mathématiques',
    double coefficient = 4,
  }) => subjects.create(
    SubjectDraft(
      classroomId: classroom ?? classA,
      name: name,
      coefficient: coefficient,
    ),
  );

  EvaluationDraft draft(
    int subjectId, {
    String title = 'Devoir 1',
    double max = 20,
    double coefficient = 1,
    int trimester = 1,
  }) => EvaluationDraft(
    subjectId: subjectId,
    title: title,
    kind: EvaluationKind.assignment,
    date: DateTime(2026, 10, 12),
    trimester: trimester,
    maxScore: max,
    coefficient: coefficient,
  );

  group('matières', () {
    test('création avec nom nettoyé et coefficient', () async {
      final s = await subject(
        name: '  Sciences   physiques ',
        coefficient: 2.5,
      );
      expect(s.name, 'Sciences physiques');
      expect(s.coefficient, 2.5);
      expect((await subjects.fetchAll()).length, 1);
    });

    test('doublon refusé dans la classe, accepté dans une autre', () async {
      await subject(name: 'Français');
      await expectLater(subject(name: ' FRANCAIS '), _refused('existe déjà'));
      await subject(name: 'Français', classroom: classB);
      expect((await subjects.fetchAll()).length, 2);
    });

    test('coefficients et noms invalides refusés', () async {
      for (final bad in [0.0, -1.0, 100.5, 1.005]) {
        await expectLater(
          subject(coefficient: bad),
          throwsA(isA<AppException>()),
          reason: '$bad',
        );
      }
      await expectLater(subject(name: '  '), _refused('nom'));
      await expectLater(
        subject(classroom: 9999),
        _refused('classe n’existe plus'),
      );
      expect(await subjects.fetchAll(), isEmpty);
    });

    test('modification : coefficient changé, doublon refusé', () async {
      final maths = await subject();
      final french = await subject(name: 'Français', coefficient: 3);
      final updated = await subjects.update(
        maths.id,
        SubjectDraft(classroomId: classA, name: 'Maths', coefficient: 5),
      );
      expect((updated.name, updated.coefficient), ('Maths', 5.0));
      await expectLater(
        subjects.update(
          french.id,
          SubjectDraft(classroomId: classA, name: 'maths', coefficient: 3),
        ),
        _refused('existe déjà'),
      );
      expect((await subjects.find(french.id))!.name, 'Français');
      await expectLater(
        subjects.update(
          9999,
          SubjectDraft(classroomId: classA, name: 'X', coefficient: 1),
        ),
        _refused('n’existe plus'),
      );
    });

    test(
      'suppression : cascade sur évaluations et notes, avec impact',
      () async {
        final maths = await subject();
        final e = await evaluations.create(draft(maths.id));
        await grades.saveGrades(e.id, [
          GradeEntry(studentId: aly.id, score: 12),
          GradeEntry(studentId: bintou.id, score: 14),
        ]);
        final impact = await subjects.impact(maths.id);
        expect((impact.evaluations, impact.grades), (1, 2));
        expect(impact.describe(), '1 évaluation et 2 notes');
        await subjects.delete(maths.id);
        expect(await db.query('evaluations'), isEmpty);
        expect(await db.query('grades'), isEmpty);
        await expectLater(subjects.delete(maths.id), _refused('n’existe plus'));
      },
    );

    test('copie depuis une autre classe sans écraser l’existant', () async {
      await subject(name: 'Maths', coefficient: 4);
      await subject(name: 'Français', coefficient: 3);
      await subject(name: 'Maths', coefficient: 2, classroom: classB);
      final copied = await subjects.copyFromClassroom(classA, classB);
      expect(copied, 1);
      final inB = (await subjects.fetchAll()).where(
        (s) => s.classroomId == classB,
      );
      expect(inB.map((s) => s.name).toSet(), {'Maths', 'Français'});
      expect(
        inB.firstWhere((s) => s.name == 'Maths').coefficient,
        2,
        reason: 'la matière existante n’est pas modifiée',
      );
      await expectLater(
        subjects.copyFromClassroom(classA, classA),
        _refused('autre classe'),
      );
      expect(await subjects.copyFromClassroom(classA, classB), 0);
    });

    test('supprimer une classe supprime ses matières', () async {
      await subject();
      await subject(name: 'Anglais', classroom: classB);
      await SqliteClassroomRepository(db).delete(classA);
      expect((await subjects.fetchAll()).single.name, 'Anglais');
    });
  });

  group('évaluations', () {
    test('création et relecture', () async {
      final maths = await subject();
      final e = await evaluations.create(
        draft(
          maths.id,
          title: '  Composition  du 1er trimestre ',
          max: 40,
          coefficient: 2,
        ),
      );
      expect(e.title, 'Composition du 1er trimestre');
      expect((e.maxScore, e.coefficient, e.trimester), (40.0, 2.0, 1));
      expect(e.date, DateTime(2026, 10, 12));
      expect((await evaluations.find(e.id))!.kind, EvaluationKind.assignment);
    });

    test('saisies invalides refusées', () async {
      final maths = await subject();
      final bad = [
        draft(maths.id, title: ' '),
        draft(maths.id, max: 0),
        draft(maths.id, max: -5),
        draft(maths.id, max: 1001),
        draft(maths.id, coefficient: 0),
        draft(maths.id, trimester: 0),
        draft(maths.id, trimester: 4),
        draft(9999),
      ];
      for (final item in bad) {
        await expectLater(
          evaluations.create(item),
          throwsA(isA<AppException>()),
        );
      }
      expect(await evaluations.fetchAll(), isEmpty);
    });

    test('le barème ne peut pas passer sous une note déjà saisie', () async {
      final maths = await subject();
      final e = await evaluations.create(draft(maths.id));
      await grades.saveGrades(e.id, [
        GradeEntry(studentId: aly.id, score: 17.5),
      ]);
      await expectLater(
        evaluations.update(e.id, draft(maths.id, max: 10)),
        _refused('17,5'),
      );
      expect((await evaluations.find(e.id))!.maxScore, 20);
      final raised = await evaluations.update(
        e.id,
        draft(maths.id, title: 'Devoir 1 bis', max: 40),
      );
      expect((raised.title, raised.maxScore), ('Devoir 1 bis', 40.0));
    });

    test(
      'la matière d’une évaluation ne change pas à la modification',
      () async {
        final maths = await subject();
        final french = await subject(name: 'Français');
        final e = await evaluations.create(draft(maths.id));
        final updated = await evaluations.update(
          e.id,
          draft(french.id, title: 'Autre'),
        );
        expect(updated.subjectId, maths.id);
      },
    );

    test('suppression : les notes partent avec, impact annoncé', () async {
      final maths = await subject();
      final e = await evaluations.create(draft(maths.id));
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 12)]);
      expect((await evaluations.impact(e.id)).describe(), '1 note');
      await evaluations.delete(e.id);
      expect(await db.query('grades'), isEmpty);
      await expectLater(evaluations.delete(e.id), _refused('n’existe plus'));
    });
  });

  group('notes', () {
    late Evaluation e;

    setUp(() async {
      final maths = await subject();
      e = await evaluations.create(draft(maths.id));
    });

    test('enregistre, relit et met à jour sans doublon', () async {
      await grades.saveGrades(e.id, [
        GradeEntry(studentId: aly.id, score: 12.5, comment: '  Bien  '),
        GradeEntry(studentId: bintou.id, score: 8),
      ]);
      var saved = await grades.forEvaluation(e.id);
      expect(saved.length, 2);
      final first = saved.firstWhere((g) => g.studentId == aly.id);
      expect((first.score, first.comment), (12.5, 'Bien'));

      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 15)]);
      saved = await grades.forEvaluation(e.id);
      expect(saved.length, 2);
      expect(saved.firstWhere((g) => g.studentId == aly.id).score, 15);
      expect(saved.firstWhere((g) => g.studentId == aly.id).comment, isNull);
    });

    test('note vide : aucune ligne, jamais un zéro', () async {
      await grades.saveGrades(e.id, [
        GradeEntry(studentId: aly.id, score: 12),
        GradeEntry(studentId: bintou.id),
      ]);
      expect((await grades.forEvaluation(e.id)).map((g) => g.studentId), [
        aly.id,
      ]);
      // Effacer une note existante la supprime.
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id)]);
      expect(await grades.forEvaluation(e.id), isEmpty);
    });

    test('un vrai zéro est enregistré', () async {
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 0)]);
      final saved = await grades.forEvaluation(e.id);
      expect(saved.single.score, 0);
    });

    test('refus : négatif, au-dessus du barème, trop de décimales', () async {
      for (final bad in [-1.0, 20.5, 100.0, 12.345]) {
        await expectLater(
          grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: bad)]),
          throwsA(isA<AppException>()),
          reason: '$bad',
        );
      }
      expect(await grades.forEvaluation(e.id), isEmpty);
      // Le maximum exact est accepté.
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 20)]);
      expect((await grades.forEvaluation(e.id)).single.score, 20);
    });

    test('une saisie invalide n’enregistre rien du tout', () async {
      await expectLater(
        grades.saveGrades(e.id, [
          GradeEntry(studentId: aly.id, score: 12),
          GradeEntry(studentId: bintou.id, score: 25),
        ]),
        _refused('Maximum 20'),
      );
      expect(await grades.forEvaluation(e.id), isEmpty);
    });

    test(
      'élève d’une autre classe, doublon et évaluation inconnue refusés',
      () async {
        await expectLater(
          grades.saveGrades(e.id, [
            GradeEntry(studentId: outsider.id, score: 10),
          ]),
          _refused('n’appartient pas'),
        );
        await expectLater(
          grades.saveGrades(e.id, [
            GradeEntry(studentId: aly.id, score: 10),
            GradeEntry(studentId: aly.id, score: 11),
          ]),
          _refused('deux fois'),
        );
        await expectLater(
          grades.saveGrades(9999, [GradeEntry(studentId: aly.id, score: 10)]),
          _refused('n’existe plus'),
        );
        expect(await db.query('grades'), isEmpty);
      },
    );

    test('la base refuse elle-même un doublon et une note négative', () async {
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 12)]);
      Map<String, Object?> row(double score) => {
        'evaluation_id': e.id,
        'student_id': aly.id,
        'score': score,
        'created_at': 'x',
        'updated_at': 'x',
      };
      await expectLater(
        db.insert('grades', row(5)),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.insert('grades', {...row(-1), 'student_id': bintou.id}),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('lecture par classe et par élève', () async {
      final french = await subject(name: 'Français');
      final other = await evaluations.create(draft(french.id, title: 'Dictée'));
      final inB = await subject(name: 'Maths', classroom: classB);
      final eB = await evaluations.create(draft(inB.id));
      await grades.saveGrades(e.id, [GradeEntry(studentId: aly.id, score: 12)]);
      await grades.saveGrades(other.id, [
        GradeEntry(studentId: aly.id, score: 14),
        GradeEntry(studentId: bintou.id, score: 9),
      ]);
      await grades.saveGrades(eB.id, [
        GradeEntry(studentId: outsider.id, score: 10),
      ]);

      expect((await grades.forClassroom(classA)).length, 3);
      expect((await grades.forClassroom(classB)).length, 1);
      expect((await grades.forStudent(aly.id)).length, 2);
    });

    test('supprimer un élève supprime ses notes', () async {
      await grades.saveGrades(e.id, [
        GradeEntry(studentId: aly.id, score: 12),
        GradeEntry(studentId: bintou.id, score: 14),
      ]);
      await db.delete('students', where: 'id = ?', whereArgs: [aly.id]);
      expect((await grades.forEvaluation(e.id)).single.studentId, bintou.id);
    });

    test(
      'les impacts de suppression annoncent matières, évaluations et notes',
      () async {
        await grades.saveGrades(e.id, [
          GradeEntry(studentId: aly.id, score: 12),
          GradeEntry(studentId: bintou.id, score: 14),
        ]);
        final studentImpact = await StudentRepository(db).impact(aly.id);
        expect(studentImpact.grades, 1);
        expect(studentImpact.describe(), '1 note');

        final classes = SqliteClassroomRepository(db);
        var impact = await classes.impact(classA);
        expect(
          (impact.students, impact.subjects, impact.evaluations, impact.grades),
          (2, 1, 1, 2),
        );
        expect(
          impact.describe(),
          '2 élèves, 1 matière, 1 évaluation et 2 notes',
        );

        // Aly change de classe : ses notes le suivent dans la classe B.
        await db.update(
          'students',
          {'classroom_id': classB},
          where: 'id = ?',
          whereArgs: [aly.id],
        );
        impact = await classes.impact(classA);
        expect(
          impact.grades,
          2,
          reason: 'les notes de la matière de la classe A partent avec elle',
        );
        impact = await classes.impact(classB);
        expect((impact.students, impact.grades), (2, 1));

        expect(const ClassroomImpact().describe(), isNull);
        expect(const ClassroomImpact(students: 1).describe(), '1 élève');
      },
    );

    test('le texte saisi ne peut pas altérer la base', () async {
      final s = await subject(name: "Hist'); DROP TABLE grades; --");
      expect(s.name, contains('DROP TABLE'));
      expect((await grades.forEvaluation(e.id)), isEmpty);
    });
  });
}
