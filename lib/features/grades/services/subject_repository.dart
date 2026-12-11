import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart' show firstIntValue;

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/text_utils.dart';
import '../models/subject.dart';
import 'grade_validator.dart';

/// Matières et coefficients enregistrés dans SQLite.
class SubjectRepository {
  SubjectRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'subjects';

  final Database _db;
  final DateTime Function() _clock;

  Future<List<Subject>> fetchAll() async {
    final rows = await _db.query(_table, orderBy: 'classroom_id, id');
    return rows.map(Subject.fromRow).toList();
  }

  Future<Subject?> find(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Subject.fromRow(rows.single);
  }

  Future<Subject> create(SubjectDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      await _requireClassroom(txn, clean.classroomId);
      final now = _clock().toIso8601String();
      final int id;
      try {
        id = await txn.insert(_table, {
          'classroom_id': clean.classroomId,
          'name': clean.name,
          'name_key': searchKey(clean.name),
          'coefficient': clean.coefficient,
          'created_at': now,
          'updated_at': now,
        });
      } on DatabaseException catch (error) {
        throw _translate(error);
      }
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Subject.fromRow(rows.single);
    });
  }

  /// Modifie le nom et le coefficient. La classe d'une matière ne change pas.
  Future<Subject> update(int id, SubjectDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) {
        throw const AppException('Cette matière n’existe plus.');
      }
      try {
        await txn.update(
          _table,
          {
            'name': clean.name,
            'name_key': searchKey(clean.name),
            'coefficient': clean.coefficient,
            'updated_at': _clock().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      } on DatabaseException catch (error) {
        throw _translate(error);
      }
      final updated = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Subject.fromRow(updated.single);
    });
  }

  /// Supprime la matière avec ses évaluations et leurs notes (cascade).
  Future<void> delete(int id) async {
    final count = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (count == 0) throw const AppException('Cette matière n’existe plus.');
  }

  Future<GradesImpact> impact(int id) async {
    final evaluations = firstIntValue(
      await _db.rawQuery(
        'SELECT COUNT(*) FROM evaluations WHERE subject_id = ?',
        [id],
      ),
    );
    final grades = firstIntValue(
      await _db.rawQuery(
        'SELECT COUNT(*) FROM grades g JOIN evaluations e '
        'ON e.id = g.evaluation_id WHERE e.subject_id = ?',
        [id],
      ),
    );
    return GradesImpact(evaluations: evaluations ?? 0, grades: grades ?? 0);
  }

  /// Copie les matières (nom et coefficient) d'une classe vers une autre,
  /// sans toucher à celles qui existent déjà. Renvoie le nombre copié.
  Future<int> copyFromClassroom(int sourceId, int targetId) async {
    if (sourceId == targetId) {
      throw const AppException('Choisissez une autre classe à copier.');
    }
    return _db.transaction((txn) async {
      await _requireClassroom(txn, sourceId);
      await _requireClassroom(txn, targetId);
      final source = await txn.query(
        _table,
        where: 'classroom_id = ?',
        whereArgs: [sourceId],
        orderBy: 'id',
      );
      final existing = {
        for (final row in await txn.query(
          _table,
          columns: ['name_key'],
          where: 'classroom_id = ?',
          whereArgs: [targetId],
        ))
          row['name_key']! as String,
      };
      final now = _clock().toIso8601String();
      var copied = 0;
      for (final row in source) {
        if (existing.contains(row['name_key'])) continue;
        await txn.insert(_table, {
          'classroom_id': targetId,
          'name': row['name'],
          'name_key': row['name_key'],
          'coefficient': row['coefficient'],
          'created_at': now,
          'updated_at': now,
        });
        copied++;
      }
      return copied;
    });
  }

  void _validate(SubjectDraft draft) {
    final problem =
        GradeValidator.subjectName(draft.name) ??
        GradeValidator.coefficient(draft.coefficient);
    if (problem != null) throw AppException(problem);
  }

  Future<void> _requireClassroom(DatabaseExecutor db, int id) async {
    final count = firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM classrooms WHERE id = ?', [id]),
    );
    if (count == 0) throw const AppException('Cette classe n’existe plus.');
  }

  AppException _translate(DatabaseException error) {
    if (error.isUniqueConstraintError()) {
      return const AppException('Cette matière existe déjà dans cette classe.');
    }
    throw error;
  }
}
