import '../../../core/utilities/app_exception.dart';
import '../models/classroom.dart';

/// Accès aux classes.
abstract interface class ClassroomRepository {
  /// Toutes les classes : année la plus récente d'abord, puis par nom.
  Future<List<Classroom>> fetchAll();

  Future<Classroom> create(ClassroomDraft draft);

  Future<Classroom> update(int id, ClassroomDraft draft);

  Future<void> delete(int id);

  /// Données qui seraient supprimées avec la classe.
  Future<ClassroomImpact> impact(int id);
}

/// Ce qui disparaîtra avec la suppression d'une classe.
class ClassroomImpact {
  const ClassroomImpact({
    this.students = 0,
    this.attendanceRecords = 0,
    this.subjects = 0,
    this.evaluations = 0,
    this.grades = 0,
    this.lessons = 0,
    this.events = 0,
  });

  final int students;
  final int attendanceRecords;
  final int subjects;
  final int evaluations;
  final int grades;
  final int lessons;

  /// Événements rattachés à cette classe (ceux de tout le monde restent).
  final int events;

  bool get isEmpty =>
      students == 0 &&
      attendanceRecords == 0 &&
      subjects == 0 &&
      evaluations == 0 &&
      grades == 0 &&
      lessons == 0 &&
      events == 0;

  /// Phrase affichée dans la confirmation, ou `null` s'il n'y a rien.
  String? describe() {
    String plural(int n, String one, String many) => '$n ${n > 1 ? many : one}';
    final parts = <String>[
      if (students > 0) plural(students, 'élève', 'élèves'),
      if (attendanceRecords > 0)
        plural(attendanceRecords, 'présence', 'présences'),
      if (subjects > 0) plural(subjects, 'matière', 'matières'),
      if (evaluations > 0) plural(evaluations, 'évaluation', 'évaluations'),
      if (grades > 0) plural(grades, 'note', 'notes'),
      if (lessons > 0) plural(lessons, 'cours', 'cours'),
      if (events > 0) plural(events, 'événement', 'événements'),
    ];
    if (parts.length < 2) return parts.firstOrNull;
    return '${parts.sublist(0, parts.length - 1).join(', ')} et ${parts.last}';
  }
}

/// Erreur dont le message peut être montré tel quel à l'enseignant.
class ClassroomException extends AppException {
  const ClassroomException(super.message);

  const ClassroomException.duplicate()
    : super('Une classe porte déjà ce nom pour cette année scolaire.');

  const ClassroomException.notFound() : super('Cette classe n’existe plus.');
}
