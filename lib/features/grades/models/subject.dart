import '../../../core/utilities/text_utils.dart';

/// Matière enseignée dans une classe, avec son coefficient.
class Subject {
  const Subject({
    required this.id,
    required this.classroomId,
    required this.name,
    required this.coefficient,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Subject.fromRow(Map<String, Object?> row) => Subject(
    id: row['id']! as int,
    classroomId: row['classroom_id']! as int,
    name: row['name']! as String,
    coefficient: (row['coefficient']! as num).toDouble(),
    createdAt: DateTime.parse(row['created_at']! as String),
    updatedAt: DateTime.parse(row['updated_at']! as String),
  );

  final int id;
  final int classroomId;
  final String name;
  final double coefficient;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class SubjectDraft {
  const SubjectDraft({
    required this.classroomId,
    required this.name,
    required this.coefficient,
  });

  final int classroomId;
  final String name;
  final double coefficient;

  SubjectDraft normalized() => SubjectDraft(
    classroomId: classroomId,
    name: collapseSpaces(name),
    coefficient: coefficient,
  );
}

/// Ce qui disparaît avec une matière ou une évaluation.
class GradesImpact {
  const GradesImpact({this.evaluations = 0, this.grades = 0});

  final int evaluations;
  final int grades;

  String? describe() {
    final parts = [
      if (evaluations > 0)
        '$evaluations évaluation${evaluations > 1 ? 's' : ''}',
      if (grades > 0) '$grades note${grades > 1 ? 's' : ''}',
    ];
    return parts.isEmpty ? null : parts.join(' et ');
  }
}
