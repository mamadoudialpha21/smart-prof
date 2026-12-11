import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:smart_prof/core/utilities/numbers.dart';
import 'package:smart_prof/features/grades/models/evaluation.dart';
import 'package:smart_prof/features/grades/models/grade.dart';
import 'package:smart_prof/features/grades/models/subject.dart';
import 'package:smart_prof/features/grades/services/grade_calculator.dart';
import 'package:smart_prof/features/students/models/student.dart';

Subject _subject(int id, String name, double coefficient) => Subject(
  id: id,
  classroomId: 1,
  name: name,
  coefficient: coefficient,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Evaluation _eval(
  int id,
  int subject, {
  double max = 20,
  double coefficient = 1,
  int trimester = 1,
}) => Evaluation(
  id: id,
  subjectId: subject,
  title: 'Éval $id',
  kind: EvaluationKind.assignment,
  date: DateTime(2026, 10, 1),
  trimester: trimester,
  maxScore: max,
  coefficient: coefficient,
);

Grade _grade(int evaluation, int student, double score) => Grade(
  id: evaluation * 1000 + student,
  evaluationId: evaluation,
  studentId: student,
  score: score,
);

Student _student(int id, {bool archived = false}) => Student(
  id: id,
  matricule: 'M$id',
  lastName: 'N$id',
  firstName: 'P',
  sex: Sex.male,
  classroomId: 1,
  archivedAt: archived ? DateTime(2026) : null,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

PeriodResults _compute({
  GradePeriod period = const GradePeriod.trimester(1),
  double base = 20,
  required List<Subject> subjects,
  required List<Evaluation> evaluations,
  required List<Grade> grades,
  required List<Student> students,
}) => computeResults(
  period: period,
  base: base,
  subjects: subjects,
  evaluations: evaluations,
  grades: grades,
  students: students,
);

StudentResult _of(PeriodResults r, int studentId) =>
    r.results.firstWhere((x) => x.student.id == studentId);

void main() {
  final maths = _subject(1, 'Mathématiques', 4);
  final french = _subject(2, 'Français', 2);

  test('une note est ramenée à la base choisie', () {
    expect(normalizeScore(8, 10, 20), 16);
    expect(normalizeScore(30, 40, 20), 15);
    expect(normalizeScore(14, 20, 10), 7);
  });

  test('moyenne de matière pondérée par les coefficients d’évaluation', () {
    // 14/20 (coef 1) et 8/10 = 16/20 (coef 2) : (14 + 32) / 3.
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1), _eval(2, 1, max: 10, coefficient: 2)],
      grades: [_grade(1, 1, 14), _grade(2, 1, 8)],
      students: [_student(1)],
    );
    expect(_of(r, 1).subjects.single.average, closeTo(46 / 3, 1e-9));
    expect(_of(r, 1).subjects.single.gradeCount, 2);
    expect(formatAverage(_of(r, 1).general), '15,33');
  });

  test('une note manquante est ignorée : elle n’est jamais un zéro', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1), _eval(2, 1)],
      grades: [_grade(1, 1, 14), _grade(1, 2, 10), _grade(2, 2, 12)],
      students: [_student(1), _student(2)],
    );
    expect(_of(r, 1).general, 14, reason: 'pas (14 + 0) / 2');
    expect(_of(r, 2).general, 11);
  });

  test('une vraie note de zéro, elle, est comptée', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1), _eval(2, 1)],
      grades: [_grade(1, 1, 14), _grade(2, 1, 0)],
      students: [_student(1)],
    );
    expect(_of(r, 1).general, 7);
  });

  test('moyenne générale pondérée par les coefficients de matière', () {
    final r = _compute(
      subjects: [maths, french],
      evaluations: [_eval(1, 1), _eval(2, 2)],
      grades: [_grade(1, 1, 10), _grade(2, 1, 16)],
      students: [_student(1)],
    );
    expect(_of(r, 1).general, 12, reason: '(10×4 + 16×2) / 6');
    expect(_of(r, 1).isPartial, isFalse);
  });

  test('matière sans note : exclue du calcul et signalée comme partielle', () {
    final r = _compute(
      subjects: [maths, french],
      evaluations: [_eval(1, 1), _eval(2, 2)],
      grades: [_grade(1, 1, 10), _grade(1, 2, 12), _grade(2, 2, 14)],
      students: [_student(1), _student(2)],
    );
    final first = _of(r, 1);
    expect(first.general, 10, reason: 'le français est ignoré, pas compté 0');
    expect(first.subjects[1].average, isNull);
    expect(first.subjectsCounted, 1);
    expect(first.isPartial, isTrue);
    expect(_of(r, 2).isPartial, isFalse);
  });

  test('chaque trimestre est calculé séparément', () {
    final evaluations = [_eval(1, 1), _eval(2, 1, trimester: 2)];
    final grades = [_grade(1, 1, 10), _grade(2, 1, 16)];
    PeriodResults forT(int t) => _compute(
      period: GradePeriod.trimester(t),
      subjects: [maths],
      evaluations: evaluations,
      grades: grades,
      students: [_student(1)],
    );
    expect(_of(forT(1), 1).general, 10);
    expect(_of(forT(2), 1).general, 16);
    expect(_of(forT(3), 1).general, isNull);
    expect(_of(forT(3), 1).rank, isNull);
  });

  test('moyenne annuelle : moyenne simple des trimestres disponibles', () {
    final evaluations = [
      _eval(1, 1),
      _eval(2, 1, trimester: 2),
      _eval(3, 1, trimester: 3),
    ];
    final grades = [
      _grade(1, 1, 10), _grade(2, 1, 14), _grade(3, 1, 18), // élève 1 : 3 trim.
      _grade(1, 2, 12), // élève 2 : seulement le trimestre 1
    ];
    final r = _compute(
      period: const GradePeriod.annual(),
      subjects: [maths],
      evaluations: evaluations,
      grades: grades,
      students: [_student(1), _student(2)],
    );
    expect(_of(r, 1).general, 14);
    expect(_of(r, 1).periodsCounted, 3);
    expect(_of(r, 2).general, 12);
    expect(_of(r, 2).periodsCounted, 1);
    expect(_of(r, 1).subjects.single.average, 14);
  });

  test('classement avec ex æquo : 1, 1, 3', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1)],
      grades: [
        _grade(1, 1, 15),
        _grade(1, 2, 15),
        _grade(1, 3, 12),
        _grade(1, 4, 9),
      ],
      students: [_student(3), _student(1), _student(4), _student(2)],
    );
    expect(r.results.map((x) => (x.student.id, x.rank)), [
      (1, 1),
      (2, 1),
      (3, 3),
      (4, 4),
    ]);
  });

  test('deux moyennes égales une fois arrondies sont ex æquo', () {
    // 12,344 et 12,341 s'affichent toutes deux 12,34.
    expect(rankValues({1: 12.344, 2: 12.341, 3: 12.40}), {3: 1, 1: 2, 2: 2});
    expect(rankValues({1: 12.345, 2: 12.349}), {
      1: 1,
      2: 1,
    }, reason: 'toutes deux affichées 12,35');
    expect(rankValues(<int, double>{}), isEmpty);
  });

  test('sans moyenne : pas de rang, classé après les autres', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1)],
      grades: [_grade(1, 2, 10)],
      students: [_student(1), _student(2)],
    );
    expect(r.results.map((x) => x.student.id), [2, 1]);
    expect(_of(r, 1).rank, isNull);
    expect(formatRank(_of(r, 1).rank), 'NC');
    expect(formatRank(1), '1er');
    expect(formatRank(2), '2e');
  });

  test('élève archivé : présent seulement s’il a des notes', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1)],
      grades: [_grade(1, 2, 10)],
      students: [_student(1, archived: true), _student(2, archived: true)],
    );
    expect(r.results.map((x) => x.student.id), [2]);
  });

  test('base 10 : les notes sont ramenées sur 10', () {
    final r = _compute(
      base: 10,
      subjects: [maths],
      evaluations: [_eval(1, 1, max: 20)],
      grades: [_grade(1, 1, 15)],
      students: [_student(1)],
    );
    expect(_of(r, 1).general, 7.5);
    expect(r.stats.passMark, 5);
  });

  test('statistiques de classe', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1)],
      grades: [
        _grade(1, 1, 18),
        _grade(1, 2, 10),
        _grade(1, 3, 6),
        _grade(1, 4, 14),
      ],
      students: [
        _student(1),
        _student(2),
        _student(3),
        _student(4),
        _student(5),
      ],
    );
    expect(r.stats.average, 12);
    expect(r.stats.highest, 18);
    expect(r.stats.lowest, 6);
    expect(r.stats.withAverage, 4);
    expect(r.stats.total, 5);
    expect(r.stats.passRate, 75, reason: '3 élèves sur 4 ont 10 ou plus');
    expect(r.subjectStats.single.average, 12);
    expect(r.subjectStats.single.count, 4);
  });

  test('classe sans note : aucune moyenne, aucun faux zéro', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1)],
      grades: const [],
      students: [_student(1)],
    );
    expect(r.stats.average, isNull);
    expect(r.stats.passRate, isNull);
    expect(r.stats.withAverage, 0);
    expect(r.subjectStats.single.average, isNull);
  });

  test('rang dans la matière', () {
    final r = _compute(
      subjects: [maths, french],
      evaluations: [_eval(1, 1), _eval(2, 2)],
      grades: [
        _grade(1, 1, 10), _grade(1, 2, 15), //
        _grade(2, 1, 18), _grade(2, 2, 12),
      ],
      students: [_student(1), _student(2)],
    );
    expect(_of(r, 1).subjects[0].rank, 2);
    expect(_of(r, 1).subjects[1].rank, 1);
    expect(_of(r, 2).subjects[0].rank, 1);
  });

  test('les évaluations d’autres matières ou classes sont ignorées', () {
    final r = _compute(
      subjects: [maths],
      evaluations: [_eval(1, 1), _eval(2, 99)],
      grades: [_grade(1, 1, 10), _grade(2, 1, 20)],
      students: [_student(1)],
    );
    expect(_of(r, 1).general, 10);
  });

  test('appréciation proportionnelle à la base', () {
    expect(appreciationFor(16, 20), 'Très bien');
    expect(appreciationFor(8, 10), 'Très bien');
    expect(appreciationFor(14, 20), 'Bien');
    expect(appreciationFor(12, 20), 'Assez bien');
    expect(appreciationFor(10, 20), 'Passable');
    expect(appreciationFor(9.996, 20), 'Passable', reason: 'affichée 10,00');
    expect(appreciationFor(8, 20), 'Insuffisant');
    expect(appreciationFor(3, 20), 'Faible');
    expect(appreciationFor(null, 20), isNull);
  });
}
