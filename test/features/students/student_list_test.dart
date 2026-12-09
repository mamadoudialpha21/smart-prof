import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:smart_prof/features/students/services/student_list.dart';

Student _student(
  int id,
  String last,
  String first, {
  Sex sex = Sex.male,
  int classroom = 1,
  String? matricule,
  bool archived = false,
  String? parent,
}) => Student(
  id: id,
  matricule: matricule ?? 'M$id',
  lastName: last,
  firstName: first,
  sex: sex,
  classroomId: classroom,
  parentName: parent,
  archivedAt: archived ? DateTime(2026) : null,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final all = [
    _student(1, 'DIALLO', 'Mamadou', matricule: 'M10'),
    _student(
      2,
      'BARRY',
      'Aïssatou',
      sex: Sex.female,
      classroom: 2,
      matricule: 'M2',
    ),
    _student(3, 'SOW', 'Fatoumata', sex: Sex.female, archived: true),
    _student(4, 'DIALLO', 'Aminata', sex: Sex.female, parent: 'Alpha Diallo'),
  ];

  test('par défaut : élèves actifs par ordre alphabétique', () {
    expect(filterStudents(all).map((s) => s.id), [2, 4, 1]);
  });

  test(
    'recherche sans accents, plusieurs mots, sur nom, matricule et parent',
    () {
      expect(filterStudents(all, query: 'aissatou').single.id, 2);
      expect(filterStudents(all, query: 'diallo mam').single.id, 1);
      expect(filterStudents(all, query: 'M10').single.id, 1);
      expect(filterStudents(all, query: 'alpha').single.id, 4);
      expect(filterStudents(all, query: 'zzz'), isEmpty);
    },
  );

  test('filtres par classe et par archivage', () {
    expect(filterStudents(all, classroomId: 2).single.id, 2);
    expect(filterStudents(all, archive: ArchiveFilter.archived).single.id, 3);
    expect(filterStudents(all, archive: ArchiveFilter.all).length, 4);
  });

  test('tri par matricule dans l’ordre naturel (M2 avant M10)', () {
    final ids = filterStudents(
      all,
      sort: StudentSort.matricule,
    ).map((s) => s.id);
    expect(ids.toList(), [2, 4, 1]);
  });

  test('effectifs garçons et filles', () {
    final counts = StudentCounts.of(filterStudents(all));
    expect((counts.boys, counts.girls, counts.total), (1, 2, 3));
  });
}
