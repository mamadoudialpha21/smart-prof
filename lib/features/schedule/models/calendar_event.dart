import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';

enum EventCategory {
  meeting('reunion', 'Réunion'),
  exam('examen', 'Examen ou composition'),
  holiday('conge', 'Congé ou jour férié'),
  trip('sortie', 'Sortie'),
  other('autre', 'Autre');

  const EventCategory(this.value, this.label);

  /// Valeur enregistrée dans SQLite (ne jamais la changer).
  final String value;
  final String label;

  static EventCategory fromValue(String value) => values.firstWhere(
    (c) => c.value == value,
    orElse: () => EventCategory.other,
  );
}

/// Événement du calendrier : sur un jour, sur plusieurs jours, ou à une heure.
/// Sans heure, il dure toute la journée.
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.startDate,
    required this.endDate,
    required this.createdAt,
    required this.updatedAt,
    this.startMinutes,
    this.endMinutes,
    this.classroomId,
    this.description,
  });

  factory CalendarEvent.fromRow(Map<String, Object?> row) => CalendarEvent(
    id: row['id']! as int,
    title: row['title']! as String,
    category: EventCategory.fromValue(row['category']! as String),
    startDate: parseIsoDate(row['start_date']! as String),
    endDate: parseIsoDate(row['end_date']! as String),
    startMinutes: row['start_minutes'] as int?,
    endMinutes: row['end_minutes'] as int?,
    classroomId: row['classroom_id'] as int?,
    description: row['description'] as String?,
    createdAt: DateTime.parse(row['created_at']! as String),
    updatedAt: DateTime.parse(row['updated_at']! as String),
  );

  final int id;
  final String title;
  final EventCategory category;
  final DateTime startDate;
  final DateTime endDate;
  final int? startMinutes;
  final int? endMinutes;

  /// `null` : concerne tout le monde (réunion, congé…).
  final int? classroomId;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get allDay => startMinutes == null;

  bool get multiDay => endDate.isAfter(startDate);

  bool occursOn(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(startDate) && !d.isAfter(endDate);
  }
}

class EventDraft {
  const EventDraft({
    required this.title,
    required this.category,
    required this.startDate,
    required this.endDate,
    this.startMinutes,
    this.endMinutes,
    this.classroomId,
    this.description,
  });

  final String title;
  final EventCategory category;
  final DateTime startDate;
  final DateTime endDate;
  final int? startMinutes;
  final int? endMinutes;
  final int? classroomId;
  final String? description;

  EventDraft normalized() {
    final text = collapseSpaces(description ?? '');
    return EventDraft(
      title: collapseSpaces(title),
      category: category,
      startDate: dateOnly(startDate),
      endDate: dateOnly(endDate),
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      classroomId: classroomId,
      description: text.isEmpty ? null : text,
    );
  }
}
