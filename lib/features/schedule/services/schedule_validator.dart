import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';

/// Règles de saisie de l'emploi du temps et du calendrier.
/// Chaque méthode renvoie le message à afficher, ou `null` si c'est valable.
abstract final class ScheduleValidator {
  static const maxTitleLength = 60;
  static const maxEventTitleLength = 80;
  static const maxRoomLength = 40;
  static const maxNoteLength = 200;
  static const maxDescriptionLength = 500;
  static const maxEventDays = 366;

  static String? lessonTitle(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Saisissez la matière ou le titre du cours.';
    if (text.length > maxTitleLength) {
      return 'Le titre ne doit pas dépasser $maxTitleLength caractères.';
    }
    return null;
  }

  static String? weekday(int? value) => value == null || value < 1 || value > 7
      ? 'Choisissez un jour de la semaine.'
      : null;

  static String? lessonTimes(int start, int end) {
    if (start < 0 || start >= minutesPerDay) {
      return 'L’heure de début n’est pas valable.';
    }
    if (end <= start) return 'L’heure de fin doit être après l’heure de début.';
    if (end > minutesPerDay) return 'L’heure de fin n’est pas valable.';
    return null;
  }

  static String? room(String? value) =>
      (value ?? '').trim().length > maxRoomLength
      ? 'La salle ne doit pas dépasser $maxRoomLength caractères.'
      : null;

  static String? note(String? value) =>
      (value ?? '').trim().length > maxNoteLength
      ? 'La note ne doit pas dépasser $maxNoteLength caractères.'
      : null;

  static String? eventTitle(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Saisissez le titre de l’événement.';
    if (text.length > maxEventTitleLength) {
      return 'Le titre ne doit pas dépasser $maxEventTitleLength caractères.';
    }
    return null;
  }

  static String? description(String? value) =>
      (value ?? '').trim().length > maxDescriptionLength
      ? 'La description ne doit pas dépasser $maxDescriptionLength caractères.'
      : null;

  static String? eventDates(DateTime start, DateTime end) {
    final first = dateOnly(start);
    final last = dateOnly(end);
    if (last.isBefore(first)) {
      return 'La date de fin doit être le même jour ou après la date de début.';
    }
    if (last.difference(first).inDays >= maxEventDays) {
      return 'Un événement ne peut pas durer plus d’un an.';
    }
    return null;
  }

  /// Les deux heures vont ensemble ; une heure suppose un seul jour.
  static String? eventTimes({
    required DateTime startDate,
    required DateTime endDate,
    int? start,
    int? end,
  }) {
    if (start == null && end == null) return null;
    if (start == null || end == null) {
      return 'Indiquez l’heure de début et l’heure de fin, ou aucune.';
    }
    if (dateOnly(startDate) != dateOnly(endDate)) {
      return 'Un événement sur plusieurs jours dure toute la journée.';
    }
    return lessonTimes(start, end);
  }
}
