import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/dates.dart';
import '../models/attendance.dart';

/// Présences enregistrées dans SQLite.
class AttendanceRepository {
  AttendanceRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _table = 'attendance_records';
  static const maxSession = 10;
  static const maxReasonLength = 200;

  final Database _db;
  final DateTime Function() _clock;

  /// Lignes déjà enregistrées pour un appel (classe, date, séance).
  Future<List<AttendanceRecord>> forCall(
    int classroomId,
    DateTime date,
    int session,
  ) async {
    final rows = await _db.query(
      _table,
      where: 'classroom_id = ? AND date = ? AND session = ?',
      whereArgs: [classroomId, isoDate(date), session],
    );
    return rows.map(AttendanceRecord.fromRow).toList();
  }

  /// Enregistre un appel complet. Rappeler la même classe, la même date et la
  /// même séance met à jour les lignes existantes : il n'y a jamais de doublon.
  Future<void> saveCall({
    required int classroomId,
    required DateTime date,
    required int session,
    required List<AttendanceEntry> entries,
  }) async {
    final day = dateOnly(date);
    if (day.isAfter(dateOnly(_clock()))) {
      throw const AppException(
        'On ne peut pas faire l’appel à une date à venir.',
      );
    }
    if (session < 1 || session > maxSession) {
      throw const AppException('Choisissez une séance entre 1 et 10.');
    }
    if (entries.isEmpty) {
      throw const AppException('Cette classe n’a aucun élève à appeler.');
    }
    final seen = <int>{};
    for (final entry in entries) {
      if (!seen.add(entry.studentId)) {
        throw const AppException('Un élève apparaît deux fois dans l’appel.');
      }
      if ((entry.reason?.trim().length ?? 0) > maxReasonLength) {
        throw const AppException(
          'Le motif ne doit pas dépasser $maxReasonLength caractères.',
        );
      }
    }

    await _db.transaction((txn) async {
      final members = await txn.query(
        'students',
        columns: ['id'],
        where: 'classroom_id = ?',
        whereArgs: [classroomId],
      );
      final allowed = {for (final row in members) row['id']! as int};
      if (entries.any((entry) => !allowed.contains(entry.studentId))) {
        throw const AppException(
          'Un élève de la liste n’appartient pas à cette classe.',
        );
      }
      final now = _clock().toIso8601String();
      for (final entry in entries) {
        final reason = entry.status == AttendanceStatus.present
            ? null
            : _cleanReason(entry.reason);
        final changed = await txn.update(
          _table,
          {'status': entry.status.code, 'reason': reason, 'updated_at': now},
          where:
              'student_id = ? AND classroom_id = ? AND date = ? AND session = ?',
          whereArgs: [entry.studentId, classroomId, isoDate(day), session],
        );
        if (changed == 0) {
          await txn.insert(_table, {
            'classroom_id': classroomId,
            'student_id': entry.studentId,
            'date': isoDate(day),
            'session': session,
            'status': entry.status.code,
            'reason': reason,
            'created_at': now,
            'updated_at': now,
          });
        }
      }
    });
  }

  /// Supprime un appel entier (classe, date, séance).
  Future<void> deleteCall(int classroomId, DateTime date, int session) async {
    await _db.delete(
      _table,
      where: 'classroom_id = ? AND date = ? AND session = ?',
      whereArgs: [classroomId, isoDate(date), session],
    );
  }

  /// Historique filtré, du plus récent au plus ancien.
  Future<List<AttendanceRecord>> query(AttendanceFilter filter) async {
    final where = <String>[];
    final args = <Object?>[];
    if (filter.classroomId != null) {
      where.add('classroom_id = ?');
      args.add(filter.classroomId);
    }
    if (filter.studentId != null) {
      where.add('student_id = ?');
      args.add(filter.studentId);
    }
    if (filter.from != null) {
      where.add('date >= ?');
      args.add(isoDate(filter.from!));
    }
    if (filter.to != null) {
      where.add('date <= ?');
      args.add(isoDate(filter.to!));
    }
    if (filter.statuses.isNotEmpty) {
      where.add(
        'status IN (${List.filled(filter.statuses.length, '?').join(', ')})',
      );
      args.addAll(filter.statuses.map((status) => status.code));
    }
    final rows = await _db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'date DESC, session, id',
    );
    return rows.map(AttendanceRecord.fromRow).toList();
  }

  String? _cleanReason(String? reason) {
    final text = reason?.trim();
    return text == null || text.isEmpty ? null : text;
  }
}
