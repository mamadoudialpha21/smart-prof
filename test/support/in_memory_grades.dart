import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/core/utilities/text_utils.dart';
import 'package:smart_prof/features/grades/models/evaluation.dart';
import 'package:smart_prof/features/grades/models/grade.dart';
import 'package:smart_prof/features/grades/models/subject.dart';
import 'package:smart_prof/features/grades/services/evaluation_repository.dart';
import 'package:smart_prof/features/grades/services/grade_repository.dart';
import 'package:smart_prof/features/grades/services/grade_validator.dart';
import 'package:smart_prof/features/grades/services/subject_repository.dart';

/// Données des matières, évaluations et notes partagées par les trois faux
/// dépôts. Remplace SQLite dans les tests d'interface uniquement : les vrais
/// dépôts sont testés sur SQLite dans grade_repositories_test.dart.
class InMemoryGradesData {
  final subjectRows = <int, Subject>{};
  final evaluationRows = <int, Evaluation>{};
  final gradeRows = <int, Grade>{};
  var _nextId = 1;

  int nextId() => _nextId++;

  late final subjects = InMemorySubjectRepository(this);
  late final evaluations = InMemoryEvaluationRepository(this);
  late final grades = InMemoryGradeRepository(this);

  /// Matière créée directement, sans passer par l'interface.
  Future<Subject> addSubject(
    int classroomId,
    String name, {
    double coefficient = 1,
  }) => subjects.create(
    SubjectDraft(
      classroomId: classroomId,
      name: name,
      coefficient: coefficient,
    ),
  );

  Future<Evaluation> addEvaluation(
    int subjectId,
    String title, {
    double max = 20,
    double coefficient = 1,
    int trimester = 1,
    DateTime? date,
  }) => evaluations.create(
    EvaluationDraft(
      subjectId: subjectId,
      title: title,
      kind: EvaluationKind.assignment,
      date: date ?? DateTime(2026, 10, 12),
      trimester: trimester,
      maxScore: max,
      coefficient: coefficient,
    ),
  );

  Future<void> addGrades(int evaluationId, Map<int, double?> scores) =>
      grades.saveGrades(evaluationId, [
        for (final entry in scores.entries)
          GradeEntry(studentId: entry.key, score: entry.value),
      ]);

  /// Notes enregistrées pour une évaluation : élève -> note.
  Map<int, double> scoresOf(int evaluationId) => {
    for (final g in gradeRows.values)
      if (g.evaluationId == evaluationId) g.studentId: g.score,
  };

  Subject _subjectOrThrow(int id) =>
      subjectRows[id] ??
      (throw const AppException('Cette matière n’existe plus.'));
}

class InMemorySubjectRepository implements SubjectRepository {
  InMemorySubjectRepository(this._data);

  final InMemoryGradesData _data;
  final _now = DateTime(2026, 1, 1);

  void _check(SubjectDraft draft, {int? exceptId}) {
    final clean = draft.normalized();
    final error =
        GradeValidator.subjectName(clean.name) ??
        GradeValidator.coefficient(clean.coefficient);
    if (error != null) throw AppException(error);
    final key = searchKey(clean.name);
    final duplicate = _data.subjectRows.values.any(
      (s) =>
          s.id != exceptId &&
          s.classroomId == clean.classroomId &&
          searchKey(s.name) == key,
    );
    if (duplicate) {
      throw const AppException('Cette matière existe déjà dans cette classe.');
    }
  }

  @override
  Future<List<Subject>> fetchAll() async =>
      _data.subjectRows.values.toList()..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<Subject?> find(int id) async => _data.subjectRows[id];

  @override
  Future<Subject> create(SubjectDraft draft) async {
    _check(draft);
    final clean = draft.normalized();
    final subject = Subject(
      id: _data.nextId(),
      classroomId: clean.classroomId,
      name: clean.name,
      coefficient: clean.coefficient,
      createdAt: _now,
      updatedAt: _now,
    );
    return _data.subjectRows[subject.id] = subject;
  }

  @override
  Future<Subject> update(int id, SubjectDraft draft) async {
    final current = _data._subjectOrThrow(id);
    _check(draft, exceptId: id);
    final clean = draft.normalized();
    return _data.subjectRows[id] = Subject(
      id: id,
      classroomId: current.classroomId,
      name: clean.name,
      coefficient: clean.coefficient,
      createdAt: current.createdAt,
      updatedAt: _now,
    );
  }

  @override
  Future<void> delete(int id) async {
    _data._subjectOrThrow(id);
    final evaluationIds = {
      for (final e in _data.evaluationRows.values)
        if (e.subjectId == id) e.id,
    };
    _data.gradeRows.removeWhere(
      (_, g) => evaluationIds.contains(g.evaluationId),
    );
    _data.evaluationRows.removeWhere((_, e) => e.subjectId == id);
    _data.subjectRows.remove(id);
  }

  @override
  Future<GradesImpact> impact(int id) async {
    final evaluationIds = {
      for (final e in _data.evaluationRows.values)
        if (e.subjectId == id) e.id,
    };
    return GradesImpact(
      evaluations: evaluationIds.length,
      grades: _data.gradeRows.values
          .where((g) => evaluationIds.contains(g.evaluationId))
          .length,
    );
  }

  @override
  Future<int> copyFromClassroom(int sourceId, int targetId) async {
    if (sourceId == targetId) {
      throw const AppException('Choisissez une autre classe à copier.');
    }
    var copied = 0;
    final source = _data.subjectRows.values
        .where((s) => s.classroomId == sourceId)
        .toList();
    for (final subject in source) {
      final exists = _data.subjectRows.values.any(
        (s) =>
            s.classroomId == targetId &&
            searchKey(s.name) == searchKey(subject.name),
      );
      if (exists) continue;
      await create(
        SubjectDraft(
          classroomId: targetId,
          name: subject.name,
          coefficient: subject.coefficient,
        ),
      );
      copied++;
    }
    return copied;
  }
}

class InMemoryEvaluationRepository implements EvaluationRepository {
  InMemoryEvaluationRepository(this._data);

  final InMemoryGradesData _data;

  void _check(EvaluationDraft draft) {
    _data._subjectOrThrow(draft.subjectId);
    final clean = draft.normalized();
    final error =
        GradeValidator.title(clean.title) ??
        GradeValidator.maxScore(clean.maxScore) ??
        GradeValidator.coefficient(clean.coefficient) ??
        GradeValidator.trimester(clean.trimester);
    if (error != null) throw AppException(error);
  }

  @override
  Future<List<Evaluation>> fetchAll() async =>
      _data.evaluationRows.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<Evaluation?> find(int id) async => _data.evaluationRows[id];

  @override
  Future<Evaluation> create(EvaluationDraft draft) async {
    _check(draft);
    final clean = draft.normalized();
    final evaluation = Evaluation(
      id: _data.nextId(),
      subjectId: clean.subjectId,
      title: clean.title,
      kind: clean.kind,
      date: clean.date,
      trimester: clean.trimester,
      maxScore: clean.maxScore,
      coefficient: clean.coefficient,
    );
    return _data.evaluationRows[evaluation.id] = evaluation;
  }

  @override
  Future<Evaluation> update(int id, EvaluationDraft draft) async {
    final current = _data.evaluationRows[id];
    if (current == null) {
      throw const AppException('Cette évaluation n’existe plus.');
    }
    _check(draft);
    final clean = draft.normalized();
    final highest = _data.gradeRows.values
        .where((g) => g.evaluationId == id)
        .fold<double>(0, (m, g) => g.score > m ? g.score : m);
    if (clean.maxScore < highest) {
      throw AppException(
        'Une note déjà saisie vaut ${highest.toString().replaceAll('.', ',')} : '
        'le barème ne peut pas être plus bas.',
      );
    }
    return _data.evaluationRows[id] = Evaluation(
      id: id,
      subjectId: current.subjectId,
      title: clean.title,
      kind: clean.kind,
      date: clean.date,
      trimester: clean.trimester,
      maxScore: clean.maxScore,
      coefficient: clean.coefficient,
    );
  }

  @override
  Future<void> delete(int id) async {
    if (!_data.evaluationRows.containsKey(id)) {
      throw const AppException('Cette évaluation n’existe plus.');
    }
    _data.gradeRows.removeWhere((_, g) => g.evaluationId == id);
    _data.evaluationRows.remove(id);
  }

  @override
  Future<GradesImpact> impact(int id) async => GradesImpact(
    grades: _data.gradeRows.values.where((g) => g.evaluationId == id).length,
  );
}

class InMemoryGradeRepository implements GradeRepository {
  InMemoryGradeRepository(this._data);

  final InMemoryGradesData _data;

  @override
  Future<List<Grade>> forEvaluation(int evaluationId) async => [
    for (final g in _data.gradeRows.values)
      if (g.evaluationId == evaluationId) g,
  ];

  @override
  Future<List<Grade>> forClassroom(int classroomId) async {
    final evaluationIds = {
      for (final e in _data.evaluationRows.values)
        if (_data.subjectRows[e.subjectId]?.classroomId == classroomId) e.id,
    };
    return [
      for (final g in _data.gradeRows.values)
        if (evaluationIds.contains(g.evaluationId)) g,
    ];
  }

  @override
  Future<List<Grade>> forStudent(int studentId) async => [
    for (final g in _data.gradeRows.values)
      if (g.studentId == studentId) g,
  ];

  @override
  Future<void> saveGrades(int evaluationId, List<GradeEntry> entries) async {
    final evaluation = _data.evaluationRows[evaluationId];
    if (evaluation == null) {
      throw const AppException('Cette évaluation n’existe plus.');
    }
    // Tout est vérifié avant d'écrire : une erreur n'enregistre rien.
    for (final entry in entries) {
      final score = entry.score;
      final error = score == null
          ? null
          : GradeValidator.score(score, evaluation.maxScore);
      if (error != null) throw AppException(error);
    }
    for (final entry in entries) {
      final existing = _data.gradeRows.values
          .where(
            (g) =>
                g.evaluationId == evaluationId &&
                g.studentId == entry.studentId,
          )
          .firstOrNull;
      final score = entry.score;
      if (score == null) {
        if (existing != null) _data.gradeRows.remove(existing.id);
        continue;
      }
      final id = existing?.id ?? _data.nextId();
      final comment = collapseSpaces(entry.comment ?? '');
      _data.gradeRows[id] = Grade(
        id: id,
        evaluationId: evaluationId,
        studentId: entry.studentId,
        score: score,
        comment: comment.isEmpty ? null : comment,
      );
    }
  }
}
