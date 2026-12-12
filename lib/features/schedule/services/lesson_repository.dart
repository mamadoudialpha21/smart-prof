import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';
import '../models/lesson.dart';
import 'schedule_validator.dart';

/// Message affiché quand un cours chevauche [other] : même texte pour la vraie
/// base et pour les faux dépôts des tests d'interface.
String lessonConflictMessage({
  required String title,
  required String className,
  required int weekday,
  required int startMinutes,
  required int endMinutes,
}) =>
    'Conflit d’horaire : « $title » (classe $className) '
    'occupe déjà le ${weekdayNamesFr[weekday - 1]} '
    'de ${formatMinutes(startMinutes)} à ${formatMinutes(endMinutes)}.';

/// Cours de l'emploi du temps enregistrés dans SQLite.
///
/// L'enseignant ne peut pas être à deux endroits à la fois : un cours qui en
/// chevauche un autre, dans n'importe quelle classe, est refusé.
class LessonRepository {
  LessonRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'lessons';

  final Database _db;
  final DateTime Function() _clock;

  Future<List<Lesson>> fetchAll() async {
    final rows = await _db.query(
      _table,
      orderBy: 'weekday, start_minutes, end_minutes, id',
    );
    return rows.map(Lesson.fromRow).toList();
  }

  Future<Lesson?> find(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Lesson.fromRow(rows.single);
  }

  Future<Lesson> create(LessonDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      await _requireClassroom(txn, clean.classroomId);
      await _refuseConflict(txn, clean);
      final now = _clock().toIso8601String();
      final id = await txn.insert(_table, {
        ..._values(clean),
        'created_at': now,
        'updated_at': now,
      });
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Lesson.fromRow(rows.single);
    });
  }

  Future<Lesson> update(int id, LessonDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (existing.isEmpty) {
        throw const AppException('Ce cours n’existe plus.');
      }
      await _requireClassroom(txn, clean.classroomId);
      await _refuseConflict(txn, clean, exceptId: id);
      await txn.update(
        _table,
        {..._values(clean), 'updated_at': _clock().toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return Lesson.fromRow(rows.single);
    });
  }

  Future<void> delete(int id) async {
    final count = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (count == 0) throw const AppException('Ce cours n’existe plus.');
  }

  Map<String, Object?> _values(LessonDraft draft) => {
    'classroom_id': draft.classroomId,
    'title': draft.title,
    'weekday': draft.weekday,
    'start_minutes': draft.startMinutes,
    'end_minutes': draft.endMinutes,
    'room': draft.room,
    'note': draft.note,
  };

  void _validate(LessonDraft draft) {
    final error =
        ScheduleValidator.lessonTitle(draft.title) ??
        ScheduleValidator.weekday(draft.weekday) ??
        ScheduleValidator.lessonTimes(draft.startMinutes, draft.endMinutes) ??
        ScheduleValidator.room(draft.room) ??
        ScheduleValidator.note(draft.note);
    if (error != null) throw AppException(error);
  }

  Future<void> _requireClassroom(DatabaseExecutor db, int id) async {
    final rows = await db.query(
      'classrooms',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw const AppException('Cette classe n’existe plus.');
  }

  Future<void> _refuseConflict(
    DatabaseExecutor db,
    LessonDraft draft, {
    int? exceptId,
  }) async {
    final rows = await db.rawQuery(
      'SELECT l.title, l.start_minutes, l.end_minutes, c.name '
      'FROM lessons l JOIN classrooms c ON c.id = l.classroom_id '
      'WHERE l.weekday = ? AND l.start_minutes < ? AND l.end_minutes > ? '
      'AND l.id != ? ORDER BY l.start_minutes LIMIT 1',
      [draft.weekday, draft.endMinutes, draft.startMinutes, exceptId ?? -1],
    );
    if (rows.isEmpty) return;
    final other = rows.single;
    throw AppException(
      lessonConflictMessage(
        title: other['title']! as String,
        className: other['name']! as String,
        weekday: draft.weekday,
        startMinutes: other['start_minutes']! as int,
        endMinutes: other['end_minutes']! as int,
      ),
    );
  }
}
