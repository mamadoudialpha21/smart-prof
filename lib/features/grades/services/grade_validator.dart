import '../../../core/utilities/numbers.dart';

/// Règles de saisie des matières, évaluations et notes.
/// Chaque méthode renvoie le message à afficher, ou `null` si c'est valable.
abstract final class GradeValidator {
  static const maxNameLength = 60;
  static const maxTitleLength = 80;
  static const maxCoefficient = 100.0;
  static const maxScoreLimit = 1000.0;
  static const maxCommentLength = 200;

  static String? subjectName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Saisissez le nom de la matière.';
    if (text.length > maxNameLength) {
      return 'Le nom ne doit pas dépasser $maxNameLength caractères.';
    }
    return null;
  }

  static String? title(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Saisissez le titre de l’évaluation.';
    if (text.length > maxTitleLength) {
      return 'Le titre ne doit pas dépasser $maxTitleLength caractères.';
    }
    return null;
  }

  static String? coefficientText(String? value) {
    final number = parseDecimal(value);
    if (number == null) return 'Saisissez un nombre, par exemple 2 ou 1,5.';
    return coefficient(number);
  }

  static String? coefficient(double value) {
    if (value <= 0) return 'Le coefficient doit être supérieur à 0.';
    if (value > maxCoefficient) {
      return 'Le coefficient ne doit pas dépasser ${maxCoefficient.round()}.';
    }
    if (!hasAtMostDecimals(value)) return 'Au plus 2 décimales.';
    return null;
  }

  static String? maxScoreText(String? value) {
    final number = parseDecimal(value);
    if (number == null) return 'Saisissez le barème, par exemple 20.';
    return maxScore(number);
  }

  static String? maxScore(double value) {
    if (value <= 0) return 'Le barème doit être supérieur à 0.';
    if (value > maxScoreLimit) {
      return 'Le barème ne doit pas dépasser ${maxScoreLimit.round()}.';
    }
    if (!hasAtMostDecimals(value)) return 'Au plus 2 décimales.';
    return null;
  }

  static String? trimester(int? value) =>
      value == null || value < 1 || value > 3
      ? 'Choisissez un trimestre.'
      : null;

  /// Note saisie dans une case : vide = pas de note (valable).
  static String? scoreText(String? value, double maxScore) {
    if ((value ?? '').trim().isEmpty) return null;
    final number = parseDecimal(value);
    if (number == null) return 'Nombre invalide.';
    return score(number, maxScore);
  }

  static String? score(double value, double maxScore) {
    if (value < 0) return 'Une note ne peut pas être négative.';
    if (value > maxScore) {
      return 'Maximum ${formatScore(maxScore)}.';
    }
    if (!hasAtMostDecimals(value)) return 'Au plus 2 décimales.';
    return null;
  }

  static String? comment(String? value) =>
      (value ?? '').trim().length > maxCommentLength
      ? 'Le commentaire ne doit pas dépasser $maxCommentLength caractères.'
      : null;

  static String? averageBase(double? value) {
    if (value == null) return 'Saisissez un nombre, par exemple 20.';
    if (value < 5 || value > 100) return 'La base doit être entre 5 et 100.';
    if (!hasAtMostDecimals(value, 0)) {
      return 'La base doit être un nombre entier.';
    }
    return null;
  }
}
