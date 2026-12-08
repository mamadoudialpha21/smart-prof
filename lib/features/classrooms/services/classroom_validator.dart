import '../../../core/utilities/school_year.dart';
import '../../../core/utilities/text_utils.dart';
import '../models/classroom.dart';

/// Règles de saisie d'une classe. Chaque méthode renvoie `null` si la valeur
/// est correcte, sinon un message compréhensible.
abstract final class ClassroomValidator {
  static const maxNameLength = 60;
  static const maxLevelLength = 40;
  static const maxCapacity = 500;
  static const maxDescriptionLength = 500;

  static String? name(String? value) {
    final text = collapseSpaces(value ?? '');
    if (text.isEmpty) return 'Saisissez le nom de la classe.';
    if (text.length > maxNameLength) {
      return 'Le nom ne doit pas dépasser $maxNameLength caractères.';
    }
    return null;
  }

  static String? level(String? value) {
    final text = collapseSpaces(value ?? '');
    if (text.isEmpty) return 'Choisissez le niveau scolaire.';
    if (text.length > maxLevelLength) {
      return 'Le niveau ne doit pas dépasser $maxLevelLength caractères.';
    }
    return null;
  }

  static String? schoolYear(String? value) =>
      isValidSchoolYear(value?.trim() ?? '')
      ? null
      : 'Choisissez une année scolaire valide.';

  /// Champ texte facultatif de l'effectif prévu.
  static String? capacityText(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final number = int.tryParse(text);
    if (number == null) return 'Saisissez un nombre entier.';
    return capacity(number);
  }

  static String? capacity(int? value) {
    if (value == null) return null;
    if (value < 1 || value > maxCapacity) {
      return 'L’effectif doit être compris entre 1 et $maxCapacity.';
    }
    return null;
  }

  static String? description(String? value) =>
      (value?.trim().length ?? 0) > maxDescriptionLength
      ? 'La description ne doit pas dépasser $maxDescriptionLength caractères.'
      : null;

  /// Première erreur trouvée dans un brouillon, ou `null`.
  static String? firstError(ClassroomDraft draft) =>
      name(draft.name) ??
      level(draft.level) ??
      schoolYear(draft.schoolYear) ??
      capacity(draft.capacity) ??
      description(draft.description);
}
