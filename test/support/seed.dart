import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:smart_prof/features/students/services/student_repository.dart';
import 'package:sqflite_common/sqlite_api.dart';

/// Données d'exemple pour les tests (jamais utilisées par l'application).
Future<Classroom> seedClassroom(
  Database db, {
  String name = '7ème A',
  String year = '2026-2027',
}) {
  return SqliteClassroomRepository(
    db,
  ).create(ClassroomDraft(name: name, level: '7ème année', schoolYear: year));
}

Future<Student> seedStudent(
  Database db,
  int classroomId, {
  String last = 'Diallo',
  String first = 'Mamadou',
  Sex sex = Sex.male,
  String? matricule,
  DateTime? now,
}) {
  return StudentRepository(db, clock: now == null ? null : () => now).create(
    StudentDraft(
      lastName: last,
      firstName: first,
      sex: sex,
      classroomId: classroomId,
      matricule: matricule,
    ),
  );
}
