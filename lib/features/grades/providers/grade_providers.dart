import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_revision.dart';
import '../../../core/database/database_provider.dart';
import '../../settings/providers/settings_providers.dart';
import '../../students/providers/student_providers.dart';
import '../models/evaluation.dart';
import '../models/grade.dart';
import '../models/subject.dart';
import '../services/evaluation_repository.dart';
import '../services/grade_calculator.dart';
import '../services/grade_repository.dart';
import '../services/subject_repository.dart';

final subjectRepositoryProvider = Provider<SubjectRepository>(
  (ref) => SubjectRepository(ref.watch(databaseProvider)),
);

final evaluationRepositoryProvider = Provider<EvaluationRepository>(
  (ref) => EvaluationRepository(ref.watch(databaseProvider)),
);

final gradeRepositoryProvider = Provider<GradeRepository>(
  (ref) => GradeRepository(ref.watch(databaseProvider)),
);

/// Matières de toutes les classes. Relues après chaque modification.
final subjectsProvider = FutureProvider<List<Subject>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(subjectRepositoryProvider).fetchAll();
});

final evaluationsProvider = FutureProvider<List<Evaluation>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(evaluationRepositoryProvider).fetchAll();
});

/// Notes saisies pour une évaluation.
final evaluationGradesProvider = FutureProvider.family<List<Grade>, int>((
  ref,
  evaluationId,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(gradeRepositoryProvider).forEvaluation(evaluationId);
});

/// Toutes les notes des évaluations d'une classe.
final classroomGradesProvider = FutureProvider.family<List<Grade>, int>((
  ref,
  classroomId,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(gradeRepositoryProvider).forClassroom(classroomId);
});

/// Résultats demandés : une classe et une période.
class ResultsQuery {
  const ResultsQuery(this.classroomId, this.period);

  final int classroomId;
  final GradePeriod period;

  @override
  bool operator ==(Object other) =>
      other is ResultsQuery &&
      other.classroomId == classroomId &&
      other.period == period;

  @override
  int get hashCode => Object.hash(classroomId, period);
}

/// Moyennes et classement d'une classe pour une période.
///
/// Les élèves de la classe sont ceux qui y sont inscrits aujourd'hui,
/// archivés compris : un archivé n'apparaît que s'il a des notes.
final periodResultsProvider =
    Provider.family<AsyncValue<PeriodResults>, ResultsQuery>((ref, query) {
      final subjects = ref.watch(subjectsProvider);
      final evaluations = ref.watch(evaluationsProvider);
      final grades = ref.watch(classroomGradesProvider(query.classroomId));
      final students = ref.watch(studentsProvider);
      final base = ref.watch(settingsProvider.select((s) => s.averageBase));

      for (final source in [subjects, evaluations, grades, students]) {
        if (source case AsyncError(:final error, :final stackTrace)) {
          return AsyncError(error, stackTrace);
        }
      }
      final allSubjects = subjects.value;
      final allEvaluations = evaluations.value;
      final allGrades = grades.value;
      final allStudents = students.value;
      if (allSubjects == null ||
          allEvaluations == null ||
          allGrades == null ||
          allStudents == null) {
        return const AsyncLoading();
      }
      return AsyncData(
        computeResults(
          period: query.period,
          base: base.toDouble(),
          subjects: [
            for (final s in allSubjects)
              if (s.classroomId == query.classroomId) s,
          ],
          evaluations: allEvaluations,
          grades: allGrades,
          students: [
            for (final s in allStudents)
              if (s.classroomId == query.classroomId) s,
          ],
        ),
      );
    });

final gradesControllerProvider = Provider<GradesController>(
  GradesController.new,
);

/// Modifications des matières, évaluations et notes : écrit dans SQLite, puis
/// prévient les écrans.
class GradesController {
  GradesController(this._ref);

  final Ref _ref;

  SubjectRepository get _subjects => _ref.read(subjectRepositoryProvider);
  EvaluationRepository get _evaluations =>
      _ref.read(evaluationRepositoryProvider);
  GradeRepository get _grades => _ref.read(gradeRepositoryProvider);

  void _changed() => _ref.read(dataRevisionProvider.notifier).bump();

  Future<Subject> createSubject(SubjectDraft draft) async {
    final subject = await _subjects.create(draft);
    _changed();
    return subject;
  }

  Future<Subject> updateSubject(int id, SubjectDraft draft) async {
    final subject = await _subjects.update(id, draft);
    _changed();
    return subject;
  }

  Future<GradesImpact> subjectImpact(int id) => _subjects.impact(id);

  Future<void> deleteSubject(int id) async {
    await _subjects.delete(id);
    _changed();
  }

  /// Renvoie le nombre de matières ajoutées.
  Future<int> copySubjects(int sourceClassroomId, int targetClassroomId) async {
    final count = await _subjects.copyFromClassroom(
      sourceClassroomId,
      targetClassroomId,
    );
    if (count > 0) _changed();
    return count;
  }

  Future<Evaluation> createEvaluation(EvaluationDraft draft) async {
    final evaluation = await _evaluations.create(draft);
    _changed();
    return evaluation;
  }

  Future<Evaluation> updateEvaluation(int id, EvaluationDraft draft) async {
    final evaluation = await _evaluations.update(id, draft);
    _changed();
    return evaluation;
  }

  Future<GradesImpact> evaluationImpact(int id) => _evaluations.impact(id);

  Future<void> deleteEvaluation(int id) async {
    await _evaluations.delete(id);
    _changed();
  }

  Future<void> saveGrades(int evaluationId, List<GradeEntry> entries) async {
    await _grades.saveGrades(evaluationId, entries);
    _changed();
  }
}
