import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/core/utilities/dates.dart';
import 'package:smart_prof/core/utilities/text_utils.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/attendance/services/attendance_repository.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:smart_prof/features/students/services/student_repository.dart';

/// Remplace SQLite dans les tests d'interface uniquement.
/// La version SQLite est testée dans student_repository_test.dart.
class InMemoryStudentRepository implements StudentRepository {
  final _students = <int, Student>{};
  var _nextId = 1;

  int get count => _students.length;

  List<Student> get all => _students.values.toList();

  @override
  Future<List<Student>> fetchAll() async =>
      all..sort((a, b) => compareNatural(a.fullName, b.fullName));

  @override
  Future<Student?> find(int id) async => _students[id];

  @override
  Future<Student> create(StudentDraft draft) async {
    final clean = draft.normalized();
    final id = _nextId++;
    return _store(
      id,
      clean,
      clean.matricule ?? 'MAT-${id.toString().padLeft(4, '0')}',
    );
  }

  @override
  Future<Student> update(int id, StudentDraft draft) async {
    final current = _students[id];
    if (current == null) throw const AppException('Cet élève n’existe plus.');
    final clean = draft.normalized();
    return _store(id, clean, clean.matricule ?? current.matricule);
  }

  @override
  Future<void> setArchived(int id, {required bool archived}) async {
    final s = _students[id];
    if (s == null) throw const AppException('Cet élève n’existe plus.');
    _students[id] = Student(
      id: s.id,
      matricule: s.matricule,
      lastName: s.lastName,
      firstName: s.firstName,
      sex: s.sex,
      classroomId: s.classroomId,
      birthDate: s.birthDate,
      parentName: s.parentName,
      parentPhone: s.parentPhone,
      address: s.address,
      photo: s.photo,
      archivedAt: archived ? DateTime(2026, 12) : null,
      createdAt: s.createdAt,
      updatedAt: s.updatedAt,
    );
  }

  @override
  Future<void> delete(int id) async {
    if (_students.remove(id) == null) {
      throw const AppException('Cet élève n’existe plus.');
    }
  }

  @override
  Future<StudentImpact> impact(int id) async => const StudentImpact();

  @override
  Future<List<TransferEntry>> history(int studentId) async => [
    TransferEntry(toLabel: 'Classe de test', movedAt: DateTime(2026, 9, 1)),
  ];

  Student _store(int id, StudentDraft clean, String matricule) {
    final key = searchKey(matricule);
    final taken = _students.values.any(
      (s) => s.id != id && searchKey(s.matricule) == key,
    );
    if (taken) {
      throw const AppException(
        'Ce matricule est déjà attribué à un autre élève.',
      );
    }
    return _students[id] = Student(
      id: id,
      matricule: matricule,
      lastName: clean.lastName,
      firstName: clean.firstName,
      sex: clean.sex,
      classroomId: clean.classroomId,
      birthDate: clean.birthDate,
      parentName: clean.parentName,
      parentPhone: clean.parentPhone,
      address: clean.address,
      photo: clean.photo,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }
}

/// Remplace SQLite dans les tests d'interface uniquement.
class InMemoryAttendanceRepository implements AttendanceRepository {
  final records = <AttendanceRecord>[];
  var _nextId = 1;

  /// Ajoute directement une ligne (préparation d'un test).
  void add({
    required int classroomId,
    required int studentId,
    required DateTime date,
    required AttendanceStatus status,
    int session = 1,
    String? reason,
  }) {
    records.add(
      AttendanceRecord(
        id: _nextId++,
        classroomId: classroomId,
        studentId: studentId,
        date: dateOnly(date),
        session: session,
        status: status,
        reason: reason,
      ),
    );
  }

  @override
  Future<List<AttendanceRecord>> forCall(
    int classroomId,
    DateTime date,
    int session,
  ) async => [
    for (final r in records)
      if (r.classroomId == classroomId &&
          r.date == dateOnly(date) &&
          r.session == session)
        r,
  ];

  @override
  Future<void> saveCall({
    required int classroomId,
    required DateTime date,
    required int session,
    required List<AttendanceEntry> entries,
  }) async {
    records.removeWhere(
      (r) =>
          r.classroomId == classroomId &&
          r.date == dateOnly(date) &&
          r.session == session,
    );
    for (final e in entries) {
      add(
        classroomId: classroomId,
        studentId: e.studentId,
        date: date,
        session: session,
        status: e.status,
        reason: e.status == AttendanceStatus.present ? null : e.reason,
      );
    }
  }

  @override
  Future<void> deleteCall(int classroomId, DateTime date, int session) async {
    records.removeWhere(
      (r) =>
          r.classroomId == classroomId &&
          r.date == dateOnly(date) &&
          r.session == session,
    );
  }

  @override
  Future<List<AttendanceRecord>> query(AttendanceFilter filter) async => [
    for (final r in records)
      if ((filter.classroomId == null || r.classroomId == filter.classroomId) &&
          (filter.studentId == null || r.studentId == filter.studentId) &&
          (filter.from == null || !r.date.isBefore(dateOnly(filter.from!))) &&
          (filter.to == null || !r.date.isAfter(dateOnly(filter.to!))) &&
          (filter.statuses.isEmpty || filter.statuses.contains(r.status)))
        r,
  ];
}
