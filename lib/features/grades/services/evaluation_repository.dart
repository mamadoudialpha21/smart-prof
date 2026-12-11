import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart' show firstIntValue;

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/numbers.dart';
import '../models/evaluation.dart';
import '../models/subject.dart';
import 'grade_validator.dart';

/// Évaluations (devoirs, compositions…) enregistrées dans SQLite.
class EvaluationRepository {
  EvaluationRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'evaluations';

  final Database _db;
  final DateTime Function() _clock;

  Future<List<Evaluation>> fetchAll() async {
    final rows = await _db.query(_table, orderBy: 'date DESC, id DESC');
    return rows.map(Evaluation.fromRow).toList();
  }

  Future<Evaluation?> find(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Evaluation.fromRow(rows.single);
  }

  Future<Evaluation> create(EvaluationDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      final subject = firstIntValue(
        await txn.rawQuery('SELECT COUNT(*) FROM subjects WHERE id = ?', [
          clean.subjectId,
        ]),
      );
      if (subject == 0) {
        throw const AppException('Cette matière n’existe plus.');
      }
      final now = _clock().toIso8601String();
      final id = await txn.insert(_table, {
        ..._values(clean),
        'created_at': now,
        'updated_at': now,
      });
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Evaluation.fromRow(rows.single);
    });
  }

  /// Modifie une évaluation. La matière ne change pas, et le barème ne peut
  /// pas descendre sous une note déjà saisie.
  Future<Evaluation> update(int id, EvaluationDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) {
        throw const AppException('Cette évaluation n’existe plus.');
      }
      final highest = (await txn.rawQuery(
        'SELECT MAX(score) AS top FROM grades WHERE evaluation_id = ?',
        [id],
      )).single['top'];
      if (highest != null && clean.maxScore < (highest as num).toDouble()) {
        throw AppException(
          'Le barème ne peut pas être inférieur à une note déjà saisie '
          '(${formatScore((highest).toDouble())}).',
        );
      }
      final values = _values(clean)..remove('subject_id');
      await txn.update(
        _table,
        {...values, 'updated_at': _clock().toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final updated = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Evaluation.fromRow(updated.single);
    });
  }

  Future<void> delete(int id) async {
    final count = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (count == 0) throw const AppException('Cette évaluation n’existe plus.');
  }

  Future<GradesImpact> impact(int id) async {
    final grades = firstIntValue(
      await _db.rawQuery(
        'SELECT COUNT(*) FROM grades WHERE evaluation_id = ?',
        [id],
      ),
    );
    return GradesImpact(grades: grades ?? 0);
  }

  void _validate(EvaluationDraft draft) {
    final problem =
        GradeValidator.title(draft.title) ??
        GradeValidator.trimester(draft.trimester) ??
        GradeValidator.maxScore(draft.maxScore) ??
        GradeValidator.coefficient(draft.coefficient);
    if (problem != null) throw AppException(problem);
  }

  Map<String, Object?> _values(EvaluationDraft draft) => {
    'subject_id': draft.subjectId,
    'title': draft.title,
    'kind': draft.kind.code,
    'date': isoDate(draft.date),
    'trimester': draft.trimester,
    'max_score': draft.maxScore,
    'coefficient': draft.coefficient,
  };
}
