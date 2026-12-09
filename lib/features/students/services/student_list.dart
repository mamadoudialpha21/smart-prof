import '../../../core/utilities/text_utils.dart';
import '../models/student.dart';

enum StudentSort { name, matricule }

enum ArchiveFilter { active, archived, all }

/// Filtre et trie la liste des élèves.
///
/// La recherche accepte plusieurs mots (« diallo mam ») et porte sur le nom,
/// le matricule et le parent, sans tenir compte des accents ni des majuscules.
List<Student> filterStudents(
  List<Student> students, {
  String query = '',
  int? classroomId,
  ArchiveFilter archive = ArchiveFilter.active,
  StudentSort sort = StudentSort.name,
}) {
  final words = searchKey(query).split(' ').where((w) => w.isNotEmpty);
  final result = [
    for (final student in students)
      if ((classroomId == null || student.classroomId == classroomId) &&
          switch (archive) {
            ArchiveFilter.active => !student.isArchived,
            ArchiveFilter.archived => student.isArchived,
            ArchiveFilter.all => true,
          } &&
          _matches(student, words))
        student,
  ];
  result.sort(
    sort == StudentSort.name
        ? (a, b) => compareNatural(a.fullName, b.fullName)
        : (a, b) => compareNatural(a.matricule, b.matricule),
  );
  return result;
}

bool _matches(Student student, Iterable<String> words) {
  if (words.isEmpty) return true;
  final text = searchKey(
    '${student.fullName} ${student.matricule} ${student.parentName ?? ''}',
  );
  return words.every(text.contains);
}

/// Effectifs d'une liste d'élèves.
class StudentCounts {
  const StudentCounts({this.boys = 0, this.girls = 0});

  factory StudentCounts.of(Iterable<Student> students) {
    var boys = 0;
    var girls = 0;
    for (final student in students) {
      if (student.sex == Sex.male) {
        boys++;
      } else {
        girls++;
      }
    }
    return StudentCounts(boys: boys, girls: girls);
  }

  final int boys;
  final int girls;

  int get total => boys + girls;
}
