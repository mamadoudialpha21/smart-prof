import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';

enum EvaluationKind {
  assignment('devoir', 'Devoir'),
  quiz('interrogation', 'Interrogation'),
  composition('composition', 'Composition'),
  exam('examen', 'Examen'),
  practical('tp', 'Travaux pratiques'),
  oral('oral', 'Oral'),
  other('autre', 'Autre');

  const EvaluationKind(this.code, this.label);

  final String code;
  final String label;

  static EvaluationKind fromCode(String code) => values.firstWhere(
    (kind) => kind.code == code,
    orElse: () => EvaluationKind.other,
  );
}

class Evaluation {
  const Evaluation({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.kind,
    required this.date,
    required this.trimester,
    required this.maxScore,
    required this.coefficient,
  });

  factory Evaluation.fromRow(Map<String, Object?> row) => Evaluation(
    id: row['id']! as int,
    subjectId: row['subject_id']! as int,
    title: row['title']! as String,
    kind: EvaluationKind.fromCode(row['kind']! as String),
    date: parseIsoDate(row['date']! as String),
    trimester: row['trimester']! as int,
    maxScore: (row['max_score']! as num).toDouble(),
    coefficient: (row['coefficient']! as num).toDouble(),
  );

  final int id;
  final int subjectId;
  final String title;
  final EvaluationKind kind;
  final DateTime date;
  final int trimester;

  /// Barème : la note maximale possible (20, 10, 40…).
  final double maxScore;
  final double coefficient;
}

class EvaluationDraft {
  const EvaluationDraft({
    required this.subjectId,
    required this.title,
    required this.kind,
    required this.date,
    required this.trimester,
    required this.maxScore,
    required this.coefficient,
  });

  final int subjectId;
  final String title;
  final EvaluationKind kind;
  final DateTime date;
  final int trimester;
  final double maxScore;
  final double coefficient;

  EvaluationDraft normalized() => EvaluationDraft(
    subjectId: subjectId,
    title: collapseSpaces(title),
    kind: kind,
    date: dateOnly(date),
    trimester: trimester,
    maxScore: maxScore,
    coefficient: coefficient,
  );
}
