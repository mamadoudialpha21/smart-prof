import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/utilities/app_exception.dart';
import '../models/grade.dart';
import 'grade_validator.dart';

/// Notes enregistrées dans SQLite.
class GradeRepository {
  GradeRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'grades';

  final Database _db;
  final DateTime Function() _clock;

  Future<List<Grade>> forEvaluation(int evaluationId) async {
    final rows = await _db.query(
      _table,
      where: 'evaluation_id = ?',
      whereArgs: [evaluationId],
    );
    return rows.map(Grade.fromRow).toList();
  }

  /// Toutes les notes des évaluations d'une classe.
  Future<List<Grade>> forClassroom(int classroomId) async {
    final rows = await _db.rawQuery(
      'SELECT g.* FROM grades g '
      'JOIN evaluations e ON e.id = g.evaluation_id '
      'JOIN subjects s ON s.id = e.subject_id '
      'WHERE s.classroom_id = ?',
      [classroomId],
    );
    return rows.map(Grade.fromRow).toList();
  }

  Future<List<Grade>> forStudent(int studentId) async {
    final rows = await _db.query(
      _table,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    return rows.map(Grade.fromRow).toList();
  }

  /// Enregistre les notes d'une évaluation en une seule opération : tout est
  /// accepté, ou rien n'est modifié. Un score `null` supprime la note.
  Future<void> saveGrades(int evaluationId, List<GradeEntry> entries) async {
    await _db.transaction((txn) async {
      final evaluation = await txn.rawQuery(
        'SELECT e.max_score AS max_score, s.classroom_id AS classroom_id '
        'FROM evaluations e JOIN subjects s ON s.id = e.subject_id '
        'WHERE e.id = ?',
        [evaluationId],
      );
      if (evaluation.isEmpty) {
        throw const AppException('Cette évaluation n’existe plus.');
      }
      final maxScore = (evaluation.single['max_score']! as num).toDouble();
      final classroomId = evaluation.single['classroom_id']! as int;
      final members = {
        for (final row in await txn.query(
          'students',
          columns: ['id'],
          where: 'classroom_id = ?',
          whereArgs: [classroomId],
        ))
          row['id']! as int,
      };

      final seen = <int>{};
      for (final entry in entries) {
        if (!seen.add(entry.studentId)) {
          throw const AppException(
            'Un élève apparaît deux fois dans la saisie.',
          );
        }
        if (!members.contains(entry.studentId)) {
          throw const AppException(
            'Un des élèves n’appartient pas à la classe de cette évaluation.',
          );
        }
        final score = entry.score;
        final problem =
            (score == null ? null : GradeValidator.score(score, maxScore)) ??
            GradeValidator.comment(entry.comment);
        if (problem != null) throw AppException(problem);
      }

      final now = _clock().toIso8601String();
      for (final entry in entries) {
        final score = entry.score;
        final where = 'evaluation_id = ? AND student_id = ?';
        final args = [evaluationId, entry.studentId];
        if (score == null) {
          await txn.delete(_table, where: where, whereArgs: args);
          continue;
        }
        final comment = entry.comment?.trim();
        final values = {
          'score': score,
          'comment': comment == null || comment.isEmpty ? null : comment,
          'updated_at': now,
        };
        final updated = await txn.update(
          _table,
          values,
          where: where,
          whereArgs: args,
        );
        if (updated == 0) {
          await txn.insert(_table, {
            'evaluation_id': evaluationId,
            'student_id': entry.studentId,
            ...values,
            'created_at': now,
          });
        }
      }
    });
  }
}
