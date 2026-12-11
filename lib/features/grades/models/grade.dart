/// Note d'un élève à une évaluation. Une note absente n'a pas de ligne :
/// elle n'est jamais comptée comme zéro.
class Grade {
  const Grade({
    required this.id,
    required this.evaluationId,
    required this.studentId,
    required this.score,
    this.comment,
  });

  factory Grade.fromRow(Map<String, Object?> row) => Grade(
    id: row['id']! as int,
    evaluationId: row['evaluation_id']! as int,
    studentId: row['student_id']! as int,
    score: (row['score']! as num).toDouble(),
    comment: row['comment'] as String?,
  );

  final int id;
  final int evaluationId;
  final int studentId;
  final double score;
  final String? comment;
}

/// Saisie d'une note : `score == null` efface la note (« pas de note »).
class GradeEntry {
  const GradeEntry({required this.studentId, this.score, this.comment});

  final int studentId;
  final double? score;
  final String? comment;
}
