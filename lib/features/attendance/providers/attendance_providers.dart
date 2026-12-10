import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_revision.dart';
import '../../../core/database/database_provider.dart';
import '../models/attendance.dart';
import '../services/attendance_repository.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(databaseProvider)),
);

/// Présences correspondant à un filtre, relues après chaque modification.
final attendanceProvider =
    FutureProvider.family<List<AttendanceRecord>, AttendanceFilter>((
      ref,
      filter,
    ) {
      ref.watch(dataRevisionProvider);
      return ref.watch(attendanceRepositoryProvider).query(filter);
    });

final attendanceControllerProvider = Provider<AttendanceController>(
  AttendanceController.new,
);

class AttendanceController {
  AttendanceController(this._ref);

  final Ref _ref;

  AttendanceRepository get _repository =>
      _ref.read(attendanceRepositoryProvider);

  Future<List<AttendanceRecord>> existingCall(
    int classroomId,
    DateTime date,
    int session,
  ) => _repository.forCall(classroomId, date, session);

  Future<void> saveCall({
    required int classroomId,
    required DateTime date,
    required int session,
    required List<AttendanceEntry> entries,
  }) async {
    await _repository.saveCall(
      classroomId: classroomId,
      date: date,
      session: session,
      entries: entries,
    );
    _ref.read(dataRevisionProvider.notifier).bump();
  }

  Future<void> deleteCall(int classroomId, DateTime date, int session) async {
    await _repository.deleteCall(classroomId, date, session);
    _ref.read(dataRevisionProvider.notifier).bump();
  }
}
