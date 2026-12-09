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
  const ClassroomImpact({this.students = 0, this.attendanceRecords = 0});

  final int students;
  final int attendanceRecords;

  bool get isEmpty => students == 0 && attendanceRecords == 0;

  /// Phrase affichée dans la confirmation, ou `null` s'il n'y a rien.
  String? describe() {
    final parts = <String>[
      if (students > 0) '$students élève${students > 1 ? 's' : ''}',
      if (attendanceRecords > 0)
        '$attendanceRecords présence${attendanceRecords > 1 ? 's' : ''}',
    ];
    return parts.isEmpty ? null : parts.join(' et ');
  }
}

/// Erreur dont le message peut être montré tel quel à l'enseignant.
class ClassroomException extends AppException {
  const ClassroomException(super.message);

  const ClassroomException.duplicate()
    : super('Une classe porte déjà ce nom pour cette année scolaire.');

  const ClassroomException.notFound() : super('Cette classe n’existe plus.');
}
