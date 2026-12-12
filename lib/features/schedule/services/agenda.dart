import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/text_utils.dart';
import '../models/calendar_event.dart';
import '../models/lesson.dart';

/// Une ligne de l'agenda d'un jour : un cours ou un événement.
class AgendaItem {
  const AgendaItem({
    required this.title,
    required this.subtitle,
    this.startMinutes,
    this.endMinutes,
    this.lesson,
    this.event,
    this.conflicts = const [],
  });

  final String title;
  final String subtitle;
  final int? startMinutes;
  final int? endMinutes;
  final Lesson? lesson;
  final CalendarEvent? event;

  /// Ce qui se chevauche avec cette ligne, prêt à afficher.
  final List<String> conflicts;

  bool get allDay => startMinutes == null;
  bool get isLesson => lesson != null;
}

String _className(Map<int, String> classNames, int id) =>
    classNames[id] ?? 'classe supprimée';

String _lessonLabel(Lesson lesson, Map<int, String> classNames) =>
    'le cours « ${lesson.title} » (classe ${_className(classNames, lesson.classroomId)}, '
    '${formatTimeRange(lesson.startMinutes, lesson.endMinutes)})';

String _eventLabel(CalendarEvent event) =>
    'l’événement « ${event.title} » '
    '(${formatTimeRange(event.startMinutes!, event.endMinutes!)})';

/// Cours (selon le jour de la semaine) et événements d'un jour, triés :
/// d'abord les événements de toute la journée, puis par heure. Deux éléments
/// qui se chevauchent portent chacun un avertissement.
List<AgendaItem> buildDayAgenda(
  DateTime date, {
  required List<Lesson> lessons,
  required List<CalendarEvent> events,
  required Map<int, String> classNames,
}) {
  final dayLessons = [
    for (final l in lessons)
      if (l.weekday == date.weekday) l,
  ];
  final dayEvents = [
    for (final e in events)
      if (e.occursOn(date)) e,
  ];

  String eventSubtitle(CalendarEvent e) {
    final parts = [
      e.category.label,
      if (e.classroomId != null)
        'classe ${_className(classNames, e.classroomId!)}',
      if (e.multiDay)
        'du ${formatDate(e.startDate)} au ${formatDate(e.endDate)}',
    ];
    return parts.join(' • ');
  }

  final timed =
      <
          ({
            int start,
            int end,
            String label,
            Lesson? lesson,
            CalendarEvent? event,
          })
        >[
          for (final l in dayLessons)
            (
              start: l.startMinutes,
              end: l.endMinutes,
              label: _lessonLabel(l, classNames),
              lesson: l,
              event: null,
            ),
          for (final e in dayEvents)
            if (!e.allDay)
              (
                start: e.startMinutes!,
                end: e.endMinutes!,
                label: _eventLabel(e),
                lesson: null,
                event: e,
              ),
        ]
        ..sort((a, b) {
          final byStart = a.start.compareTo(b.start);
          if (byStart != 0) return byStart;
          final byEnd = a.end.compareTo(b.end);
          return byEnd != 0 ? byEnd : a.label.compareTo(b.label);
        });

  final allDay = [
    for (final e in dayEvents)
      if (e.allDay) e,
  ]..sort((a, b) => compareNatural(a.title, b.title));

  return [
    for (final e in allDay)
      AgendaItem(title: e.title, subtitle: eventSubtitle(e), event: e),
    for (var i = 0; i < timed.length; i++)
      AgendaItem(
        title: timed[i].lesson?.title ?? timed[i].event!.title,
        subtitle: timed[i].lesson != null
            ? [
                'Classe ${_className(classNames, timed[i].lesson!.classroomId)}',
                if (timed[i].lesson!.room != null)
                  'salle ${timed[i].lesson!.room}',
              ].join(' • ')
            : eventSubtitle(timed[i].event!),
        startMinutes: timed[i].start,
        endMinutes: timed[i].end,
        lesson: timed[i].lesson,
        event: timed[i].event,
        conflicts: [
          for (var j = 0; j < timed.length; j++)
            if (j != i &&
                minutesOverlap(
                  timed[i].start,
                  timed[i].end,
                  timed[j].start,
                  timed[j].end,
                ))
              'Chevauche ${timed[j].label}',
        ],
      ),
  ];
}

/// Éléments avec lesquels un événement à heure fixe, pas encore enregistré,
/// se chevauche (cours du jour et autres événements). Vide pour un événement
/// de toute la journée ou sur plusieurs jours.
List<String> eventConflicts(
  CalendarEvent candidate, {
  required List<Lesson> lessons,
  required List<CalendarEvent> events,
  required Map<int, String> classNames,
}) {
  final start = candidate.startMinutes;
  final end = candidate.endMinutes;
  if (start == null || end == null) return const [];
  return [
    for (final l in lessons)
      if (l.weekday == candidate.startDate.weekday && l.overlaps(start, end))
        _lessonLabel(l, classNames),
    for (final e in events)
      if (e.id != candidate.id &&
          !e.allDay &&
          e.occursOn(candidate.startDate) &&
          minutesOverlap(start, end, e.startMinutes!, e.endMinutes!))
        _eventLabel(e),
  ];
}

/// Les jours d'un mois, rangés par semaines du lundi au dimanche ; les cases
/// avant le 1er et après le dernier jour valent `null`.
List<DateTime?> monthCells(int year, int month) {
  final leading = DateTime(year, month).weekday - 1;
  final days = DateTime(year, month + 1, 0).day;
  final total = ((leading + days + 6) ~/ 7) * 7;
  return [
    for (var i = 0; i < total; i++)
      if (i < leading || i >= leading + days)
        null
      else
        DateTime(year, month, i - leading + 1),
  ];
}

/// Cours rangés par jour de la semaine (1 = lundi), dans l'ordre des heures.
Map<int, List<Lesson>> lessonsByWeekday(Iterable<Lesson> lessons) {
  final byDay = <int, List<Lesson>>{};
  for (final l in lessons) {
    byDay.putIfAbsent(l.weekday, () => []).add(l);
  }
  for (final list in byDay.values) {
    list.sort((a, b) {
      final byStart = a.startMinutes.compareTo(b.startMinutes);
      return byStart != 0 ? byStart : a.endMinutes.compareTo(b.endMinutes);
    });
  }
  return byDay;
}
