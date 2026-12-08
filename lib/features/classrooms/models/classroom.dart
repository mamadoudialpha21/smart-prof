import '../../../core/utilities/text_utils.dart';

/// Une classe enregistrée dans la base.
class Classroom {
  const Classroom({
    required this.id,
    required this.name,
    required this.level,
    required this.schoolYear,
    required this.createdAt,
    required this.updatedAt,
    this.capacity,
    this.description,
  });

  factory Classroom.fromRow(Map<String, Object?> row) => Classroom(
    id: row['id']! as int,
    name: row['name']! as String,
    level: row['level']! as String,
    schoolYear: row['school_year']! as String,
    capacity: row['capacity'] as int?,
    description: row['description'] as String?,
    createdAt: DateTime.parse(row['created_at']! as String),
    updatedAt: DateTime.parse(row['updated_at']! as String),
  );

  final int id;
  final String name;
  final String level;
  final String schoolYear;

  /// Effectif prévu, saisi par l'enseignant.
  final int? capacity;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Données saisies dans le formulaire, avant enregistrement.
class ClassroomDraft {
  const ClassroomDraft({
    required this.name,
    required this.level,
    required this.schoolYear,
    this.capacity,
    this.description,
  });

  final String name;
  final String level;
  final String schoolYear;
  final int? capacity;
  final String? description;

  /// Nettoie les espaces ; une description vide devient « aucune ».
  ClassroomDraft normalized() {
    final text = description?.trim();
    return ClassroomDraft(
      name: collapseSpaces(name),
      level: collapseSpaces(level),
      schoolYear: schoolYear.trim(),
      capacity: capacity,
      description: text == null || text.isEmpty ? null : text,
    );
  }
}
