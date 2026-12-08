import '../models/classroom.dart';

/// Accès aux classes.
abstract interface class ClassroomRepository {
  /// Toutes les classes : année la plus récente d'abord, puis par nom.
  Future<List<Classroom>> fetchAll();

  Future<Classroom> create(ClassroomDraft draft);

  Future<Classroom> update(int id, ClassroomDraft draft);

  Future<void> delete(int id);
}

/// Erreur dont le message peut être montré tel quel à l'enseignant.
class ClassroomException implements Exception {
  const ClassroomException(this.message);

  const ClassroomException.duplicate()
    : message = 'Une classe porte déjà ce nom pour cette année scolaire.';

  const ClassroomException.notFound() : message = 'Cette classe n’existe plus.';

  final String message;

  @override
  String toString() => message;
}
