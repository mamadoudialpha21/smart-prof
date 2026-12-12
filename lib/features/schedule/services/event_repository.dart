import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/dates.dart';
import '../models/calendar_event.dart';
import 'schedule_validator.dart';

/// Événements du calendrier enregistrés dans SQLite.
class EventRepository {
  EventRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'calendar_events';

  final Database _db;
  final DateTime Function() _clock;

  Future<List<CalendarEvent>> fetchAll() async {
    final rows = await _db.query(
      _table,
      orderBy: 'start_date, start_minutes, id',
    );
    return rows.map(CalendarEvent.fromRow).toList();
  }

  Future<CalendarEvent?> find(int id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : CalendarEvent.fromRow(rows.single);
  }

  Future<CalendarEvent> create(EventDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      await _requireClassroom(txn, clean.classroomId);
      final now = _clock().toIso8601String();
      final id = await txn.insert(_table, {
        ..._values(clean),
        'created_at': now,
        'updated_at': now,
      });
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return CalendarEvent.fromRow(rows.single);
    });
  }

  Future<CalendarEvent> update(int id, EventDraft draft) async {
    final clean = draft.normalized();
    _validate(clean);
    return _db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (existing.isEmpty) {
        throw const AppException('Cet événement n’existe plus.');
      }
      await _requireClassroom(txn, clean.classroomId);
      await txn.update(
        _table,
        {..._values(clean), 'updated_at': _clock().toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
      final rows = await txn.query(_table, where: 'id = ?', whereArgs: [id]);
      return CalendarEvent.fromRow(rows.single);
    });
  }

  Future<void> delete(int id) async {
    final count = await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
    if (count == 0) throw const AppException('Cet événement n’existe plus.');
  }

  Map<String, Object?> _values(EventDraft draft) => {
    'title': draft.title,
    'category': draft.category.value,
    'start_date': isoDate(draft.startDate),
    'end_date': isoDate(draft.endDate),
    'start_minutes': draft.startMinutes,
    'end_minutes': draft.endMinutes,
    'classroom_id': draft.classroomId,
    'description': draft.description,
  };

  void _validate(EventDraft draft) {
    final error =
        ScheduleValidator.eventTitle(draft.title) ??
        ScheduleValidator.eventDates(draft.startDate, draft.endDate) ??
        ScheduleValidator.eventTimes(
          startDate: draft.startDate,
          endDate: draft.endDate,
          start: draft.startMinutes,
          end: draft.endMinutes,
        ) ??
        ScheduleValidator.description(draft.description);
    if (error != null) throw AppException(error);
  }

  Future<void> _requireClassroom(DatabaseExecutor db, int? id) async {
    if (id == null) return;
    final rows = await db.query(
      'classrooms',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw const AppException('Cette classe n’existe plus.');
  }
}
