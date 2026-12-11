import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart' show firstIntValue;

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../models/student.dart';
import 'student_validator.dart';

/// Élèves enregistrés dans SQLite.
class StudentRepository {
  StudentRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'students';

  final Database _db;
  final DateTime Function() _clock;

  /// Tous les élèves, archivés compris, par ordre alphabétique.
  Future<List<Student>> fetchAll() async {
    final rows = await _db.query(_table, orderBy: 'name_key, id');
    return rows.map(Student.fromRow).toList();
  }

  Future<Student?> find(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Student.fromRow(rows.first);
  }

  /// Crée un élève ; sans matricule, un matricule unique est attribué.
  Future<Student> create(StudentDraft draft) async {
    final clean = _validated(draft);
    return _db.transaction((txn) async {
      final label = await _classroomLabel(txn, clean.classroomId);
      final matricule = clean.matricule ?? await _nextMatricule(txn);
      final now = _clock().toIso8601String();
      final id = await _guardMatricule(
        () => txn.insert(_table, {
          ..._values(clean, matricule),
          'created_at': now,
          'updated_at': now,
        }),
      );
      await txn.insert('student_transfers', {
        'student_id': id,
        'from_label': null,
        'to_label': label,
        'moved_at': now,
      });
      return _read(txn, id);
    });
  }

  /// Modifie un élève. Un matricule laissé vide est conservé. Un changement
  /// de classe est ajouté à l'historique ; ses anciennes présences et notes
  /// restent rattachées à l'ancienne classe.
  Future<Student> update(int id, StudentDraft draft) async {
    final clean = _validated(draft);
    return _db.transaction((txn) async {
      final current = await _read(txn, id);
      final now = _clock().toIso8601String();
      await _guardMatricule(
        () => txn.update(
          _table,
          {
            ..._values(clean, clean.matricule ?? current.matricule),
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [id],
        ),
      );
      if (clean.classroomId != current.classroomId) {
        await txn.insert('student_transfers', {
          'student_id': id,
          'from_label': await _classroomLabel(txn, current.classroomId),
          'to_label': await _classroomLabel(txn, clean.classroomId),
          'moved_at': now,
        });
      }
      return _read(txn, id);
    });
  }

  /// Archive (ou désarchive) un élève : ses données restent dans les
  /// rapports et les bulletins passés.
  Future<void> setArchived(int id, {required bool archived}) async {
    final now = _clock().toIso8601String();
    final changed = await _db.update(
      _table,
      {'archived_at': archived ? now : null, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (changed == 0) throw const AppException('Cet élève n’existe plus.');
  }

  /// Supprime définitivement un élève et tout ce qui le concerne.
  Future<void> delete(int id) async {
    final removed = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (removed == 0) throw const AppException('Cet élève n’existe plus.');
  }

  Future<StudentImpact> impact(int id) async {
    final attendance = await _count(
      'SELECT COUNT(*) FROM attendance_records WHERE student_id = ?',
      id,
    );
    final grades = await _count(
      'SELECT COUNT(*) FROM grades WHERE student_id = ?',
      id,
    );
    return StudentImpact(attendanceRecords: attendance, grades: grades);
  }

  /// Passages dans les classes, du plus ancien au plus récent.
  Future<List<TransferEntry>> history(int studentId) async {
    final rows = await _db.query(
      'student_transfers',
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'moved_at, id',
    );
    return [
      for (final row in rows)
        TransferEntry(
          fromLabel: row['from_label'] as String?,
          toLabel: row['to_label']! as String,
          movedAt: DateTime.parse(row['moved_at']! as String),
        ),
    ];
  }

  Future<int> _count(String sql, int id) async {
    final rows = await _db.rawQuery(sql, [id]);
    return firstIntValue(rows) ?? 0;
  }

  StudentDraft _validated(StudentDraft draft) {
    final clean = draft.normalized();
    final error = StudentValidator.firstError(clean, _clock());
    if (error != null) throw AppException(error);
    return clean;
  }

  Map<String, Object?> _values(StudentDraft clean, String matricule) => {
    'matricule': matricule,
    'matricule_key': searchKey(matricule),
    'last_name': clean.lastName,
    'first_name': clean.firstName,
    'name_key': searchKey('${clean.lastName} ${clean.firstName}'),
    'sex': clean.sex.code,
    'birth_date': clean.birthDate == null ? null : isoDate(clean.birthDate!),
    'parent_name': clean.parentName,
    'parent_phone': clean.parentPhone,
    'address': clean.address,
    'photo': clean.photo,
    'classroom_id': clean.classroomId,
  };

  Future<Student> _read(DatabaseExecutor db, int id) async {
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) throw const AppException('Cet élève n’existe plus.');
    return Student.fromRow(rows.first);
  }

  Future<String> _classroomLabel(DatabaseExecutor db, int classroomId) async {
    final rows = await db.query(
      'classrooms',
      columns: ['name', 'school_year'],
      where: 'id = ?',
      whereArgs: [classroomId],
    );
    if (rows.isEmpty) throw const AppException('Cette classe n’existe plus.');
    return '${rows.first['name']} (${rows.first['school_year']})';
  }

  /// Format MAT-AAAA-NNNN, le numéro suivant le plus grand déjà attribué.
  Future<String> _nextMatricule(DatabaseExecutor db) async {
    final year = _clock().year;
    final prefix = 'MAT-$year-';
    final rows = await db.query(
      _table,
      columns: ['matricule_key'],
      where: 'matricule_key LIKE ?',
      whereArgs: ['${searchKey(prefix)}%'],
    );
    var highest = 0;
    for (final row in rows) {
      final key = row['matricule_key']! as String;
      final number = int.tryParse(key.substring(prefix.length));
      if (number != null && number > highest) highest = number;
    }
    return '$prefix${(highest + 1).toString().padLeft(4, '0')}';
  }

  Future<T> _guardMatricule<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const AppException(
          'Ce matricule est déjà attribué à un autre élève.',
        );
      }
      rethrow;
    }
  }
}
