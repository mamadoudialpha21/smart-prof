import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../models/student.dart';

/// Règles de saisie d'un élève : chaque méthode renvoie `null` si la valeur
/// est correcte, sinon un message compréhensible.
abstract final class StudentValidator {
  static const maxNameLength = 60;
  static const maxParentLength = 80;
  static const maxAddressLength = 200;
  static const maxMatriculeLength = 30;
  static const maxAgeYears = 40;

  static String? lastName(String? value) => _name(value, 'le nom');

  static String? firstName(String? value) => _name(value, 'le prénom');

  static String? _name(String? value, String what) {
    final text = collapseSpaces(value ?? '');
    if (text.isEmpty) return 'Saisissez $what de l’élève.';
    if (text.length > maxNameLength) {
      return 'Le texte ne doit pas dépasser $maxNameLength caractères.';
    }
    return null;
  }

  /// Facultatif.
  static String? matricule(String? value) {
    final text = collapseSpaces(value ?? '');
    if (text.isEmpty) return null;
    if (text.length > maxMatriculeLength) {
      return 'Le matricule ne doit pas dépasser $maxMatriculeLength caractères.';
    }
    if (!RegExp(r'^[A-Za-z0-9._/-]+$').hasMatch(text)) {
      return 'Le matricule ne peut contenir que des lettres, des chiffres et '
          'les signes - . _ /';
    }
    return null;
  }

  /// Facultative : une date de naissance ne peut pas être dans le futur et
  /// l'élève ne peut pas avoir plus de [maxAgeYears] ans.
  static String? birthDate(DateTime? value, DateTime today) {
    if (value == null) return null;
    final day = dateOnly(value);
    if (day.isAfter(dateOnly(today))) {
      return 'La date de naissance ne peut pas être dans le futur.';
    }
    if (ageOn(day, today) > maxAgeYears) {
      return 'Vérifiez la date de naissance.';
    }
    return null;
  }

  /// Facultatif : 6 à 20 caractères parmi chiffres, espaces et + - ( ) .
  static String? phone(String? value) {
    final text = collapseSpaces(value ?? '');
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'\D'), '').length;
    if (!RegExp(r'^[0-9+\-(). ]+$').hasMatch(text) ||
        digits < 6 ||
        text.length > 20) {
      return 'Saisissez un numéro valide, par exemple +224 620 00 00 00.';
    }
    return null;
  }

  static String? parentName(String? value) =>
      (collapseSpaces(value ?? '').length) > maxParentLength
      ? 'Le nom ne doit pas dépasser $maxParentLength caractères.'
      : null;

  static String? address(String? value) =>
      (collapseSpaces(value ?? '').length) > maxAddressLength
      ? 'L’adresse ne doit pas dépasser $maxAddressLength caractères.'
      : null;

  /// Première erreur trouvée dans un brouillon, ou `null`.
  static String? firstError(StudentDraft draft, DateTime today) =>
      lastName(draft.lastName) ??
      firstName(draft.firstName) ??
      matricule(draft.matricule) ??
      birthDate(draft.birthDate, today) ??
      parentName(draft.parentName) ??
      phone(draft.parentPhone) ??
      address(draft.address);
}
