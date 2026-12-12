import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart' show firstIntValue;

import '../../../core/utilities/text_utils.dart';
import '../models/classroom.dart';
import 'classroom_list.dart';
import 'classroom_repository.dart';
import 'classroom_validator.dart';

/// Classes enregistrées dans SQLite.
class SqliteClassroomRepository implements ClassroomRepository {
  SqliteClassroomRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'classrooms';

  final Database _db;
  final DateTime Function() _clock;

  @override
  Future<List<Classroom>> fetchAll() async {
    final rows = await _db.query(_table);
    return sortClassrooms(rows.map(Classroom.fromRow));
  }

  @override
  Future<Classroom> create(ClassroomDraft draft) async {
    final values = _values(draft);
    values['created_at'] = values['updated_at'];
    final id = await _guardDuplicate(() => _db.insert(_table, values));
    return _read(id);
  }

  @override
  Future<Classroom> update(int id, ClassroomDraft draft) async {
    final values = _values(draft);
    final changed = await _guardDuplicate(
      () => _db.update(_table, values, where: 'id = ?', whereArgs: [id]),
    );
    if (changed == 0) throw const ClassroomException.notFound();
    return _read(id);
  }

  @override
  Future<void> delete(int id) async {
    final removed = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (removed == 0) throw const ClassroomException.notFound();
  }

  @override
  Future<ClassroomImpact> impact(int id) async {
    Future<int> count(String sql) async =>
        firstIntValue(await _db.rawQuery(sql, [id])) ?? 0;
    return ClassroomImpact(
      students: await count(
        'SELECT COUNT(*) FROM students WHERE classroom_id = ?',
      ),
      attendanceRecords: await count(
        'SELECT COUNT(*) FROM attendance_records WHERE classroom_id = ?',
      ),
      subjects: await count(
        'SELECT COUNT(*) FROM subjects WHERE classroom_id = ?',
      ),
      evaluations: await count(
        'SELECT COUNT(*) FROM evaluations WHERE subject_id IN '
        '(SELECT id FROM subjects WHERE classroom_id = ?)',
      ),
      // Notes des évaluations de la classe, plus celles de ses élèves
      // (une note d'un ancien trimestre dans une autre classe part aussi).
      grades:
          firstIntValue(
            await _db.rawQuery(
              'SELECT COUNT(*) FROM grades WHERE student_id IN '
              '(SELECT id FROM students WHERE classroom_id = ?) '
              'OR evaluation_id IN (SELECT e.id FROM evaluations e '
              'JOIN subjects s ON s.id = e.subject_id '
              'WHERE s.classroom_id = ?)',
              [id, id],
            ),
          ) ??
          0,
      lessons: await count(
        'SELECT COUNT(*) FROM lessons WHERE classroom_id = ?',
      ),
      events: await count(
        'SELECT COUNT(*) FROM calendar_events WHERE classroom_id = ?',
      ),
    );
  }

  Map<String, Object?> _values(ClassroomDraft draft) {
    final clean = draft.normalized();
    final error = ClassroomValidator.firstError(clean);
    if (error != null) throw ClassroomException(error);
    return {
      'name': clean.name,
      'name_key': searchKey(clean.name),
      'level': clean.level,
      'school_year': clean.schoolYear,
      'capacity': clean.capacity,
      'description': clean.description,
      'updated_at': _clock().toIso8601String(),
    };
  }

  Future<Classroom> _read(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) throw const ClassroomException.notFound();
    return Classroom.fromRow(rows.first);
  }

  Future<T> _guardDuplicate<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const ClassroomException.duplicate();
      }
      rethrow;
    }
  }
}
