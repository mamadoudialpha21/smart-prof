import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/schedule/models/calendar_event.dart';
import 'package:smart_prof/features/schedule/models/lesson.dart';
import 'package:smart_prof/features/schedule/services/agenda.dart';

final _stamp = DateTime(2026, 9, 1);
// Le 7 septembre 2026 est un lundi.
final _monday = DateTime(2026, 9, 7);
const _names = {1: '7ème A', 2: '7ème B'};

Lesson lesson(
  int id, {
  int classroom = 1,
  String title = 'Maths',
  int weekday = 1,
  int start = 480,
  int end = 540,
  String? room,
}) => Lesson(
  id: id,
  classroomId: classroom,
  title: title,
  weekday: weekday,
  startMinutes: start,
  endMinutes: end,
  room: room,
  createdAt: _stamp,
  updatedAt: _stamp,
);

CalendarEvent event(
  int id, {
  String title = 'Réunion',
  EventCategory category = EventCategory.meeting,
  DateTime? start,
  DateTime? end,
  int? from,
  int? to,
  int? classroom,
}) {
  final day = start ?? _monday;
  return CalendarEvent(
    id: id,
    title: title,
    category: category,
    startDate: day,
    endDate: end ?? day,
    startMinutes: from,
    endMinutes: to,
    classroomId: classroom,
    createdAt: _stamp,
    updatedAt: _stamp,
  );
}

void main() {
  test('le 7 septembre 2026 est bien un lundi', () {
    expect(_monday.weekday, DateTime.monday);
  });

  group('buildDayAgenda', () {
    test('ne garde que les cours du jour de la semaine', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [
          lesson(1),
          lesson(2, weekday: 2),
          lesson(3, weekday: 1, start: 600, end: 660),
        ],
        events: const [],
        classNames: _names,
      );
      expect(items.map((i) => i.lesson!.id), [1, 3]);
    });

    test('trie par heure, événements de toute la journée en premier', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [
          lesson(1, start: 600, end: 660),
          lesson(2, start: 480, end: 540),
        ],
        events: [
          event(10, title: 'Réunion pédagogique', from: 840, to: 900),
          event(11, title: 'Journée du quartier'),
        ],
        classNames: _names,
      );
      expect(items.map((i) => i.title), [
        'Journée du quartier',
        'Maths',
        'Maths',
        'Réunion pédagogique',
      ]);
      expect(items.first.allDay, isTrue);
      expect(items.first.startMinutes, isNull);
      expect(items[1].startMinutes, 480);
    });

    test('un événement sur plusieurs jours apparaît chaque jour concerné', () {
      final holiday = event(
        1,
        title: 'Vacances',
        category: EventCategory.holiday,
        start: DateTime(2026, 9, 7),
        end: DateTime(2026, 9, 11),
      );
      for (var d = 7; d <= 11; d++) {
        final items = buildDayAgenda(
          DateTime(2026, 9, d),
          lessons: const [],
          events: [holiday],
          classNames: _names,
        );
        expect(items, hasLength(1), reason: 'jour $d');
        expect(items.single.subtitle, contains('du 07/09/2026 au 11/09/2026'));
      }
      expect(
        buildDayAgenda(
          DateTime(2026, 9, 12),
          lessons: const [],
          events: [holiday],
          classNames: _names,
        ),
        isEmpty,
      );
    });

    test('affiche la classe et la salle', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [lesson(1, classroom: 2, room: 'Salle 3')],
        events: const [],
        classNames: _names,
      );
      expect(items.single.subtitle, 'Classe 7ème B • salle Salle 3');
    });

    test('signale les chevauchements des deux côtés', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [lesson(1, start: 480, end: 540)],
        events: [event(10, title: 'Conseil', from: 520, to: 600)],
        classNames: _names,
      );
      expect(items, hasLength(2));
      expect(items[0].conflicts.single, contains('Conseil'));
      expect(items[1].conflicts.single, contains('Maths'));
    });

    test('cours qui se touchent : aucun conflit', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [
          lesson(1, start: 480, end: 540),
          lesson(2, start: 540, end: 600),
        ],
        events: const [],
        classNames: _names,
      );
      expect(items.every((i) => i.conflicts.isEmpty), isTrue);
    });

    test('un événement de toute la journée ne crée pas de conflit', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [lesson(1)],
        events: [event(10, title: 'Fête')],
        classNames: _names,
      );
      expect(items.every((i) => i.conflicts.isEmpty), isTrue);
    });

    test('classe supprimée : texte de repli, pas de plantage', () {
      final items = buildDayAgenda(
        _monday,
        lessons: [lesson(1, classroom: 99)],
        events: const [],
        classNames: _names,
      );
      expect(items.single.subtitle, contains('classe supprimée'));
    });
  });

  group('eventConflicts', () {
    test('cours du même jour qui se chevauche', () {
      // 08:20 – 09:00 chevauche le cours de 08:00, pas celui de 09:00.
      final candidate = event(0, from: 500, to: 540);
      final result = eventConflicts(
        candidate,
        lessons: [
          lesson(1),
          lesson(2, weekday: 2),
          lesson(3, start: 540, end: 600),
        ],
        events: const [],
        classNames: _names,
      );
      expect(result, hasLength(1));
      expect(result.single, contains('Maths'));
      expect(result.single, contains('7ème A'));
    });

    test('autre événement à heure fixe, sauf lui-même', () {
      final other = event(5, title: 'Conseil', from: 500, to: 560);
      final same = event(7, from: 500, to: 560);
      expect(
        eventConflicts(
          same,
          lessons: const [],
          events: [other, same],
          classNames: _names,
        ),
        hasLength(1),
      );
    });

    test('rien pour un événement de toute la journée', () {
      expect(
        eventConflicts(
          event(0),
          lessons: [lesson(1)],
          events: const [],
          classNames: _names,
        ),
        isEmpty,
      );
    });
  });

  group('monthCells', () {
    test('septembre 2026 commence un mardi : une case vide avant', () {
      final cells = monthCells(2026, 9);
      expect(cells.length % 7, 0);
      expect(cells.first, isNull);
      expect(cells[1], DateTime(2026, 9, 1));
      expect(cells.whereType<DateTime>().length, 30);
      expect(cells.whereType<DateTime>().last, DateTime(2026, 9, 30));
    });

    test('février 2026 commence un dimanche : six cases vides avant', () {
      final cells = monthCells(2026, 2);
      expect(cells.take(6), everyElement(isNull));
      expect(cells[6], DateTime(2026, 2, 1));
      expect(cells.whereType<DateTime>().length, 28);
      expect(cells.length, 35);
    });

    test('février 2028 (bissextile) a 29 jours', () {
      expect(monthCells(2028, 2).whereType<DateTime>().length, 29);
    });

    test('un mois qui commence un lundi n’a pas de case vide avant', () {
      // 1er juin 2026 est un lundi.
      final cells = monthCells(2026, 6);
      expect(cells.first, DateTime(2026, 6, 1));
    });

    test('décembre : le calcul passe bien à l’année suivante', () {
      final cells = monthCells(2026, 12).whereType<DateTime>().toList();
      expect(cells.length, 31);
      expect(cells.last, DateTime(2026, 12, 31));
    });

    test('chaque ligne de 7 cases suit lundi → dimanche', () {
      final cells = monthCells(2026, 11);
      for (var i = 0; i < cells.length; i++) {
        final day = cells[i];
        if (day != null) expect(day.weekday, i % 7 + 1);
      }
    });
  });

  test('lessonsByWeekday range par jour puis par heure', () {
    final map = lessonsByWeekday([
      lesson(1, weekday: 2, start: 600, end: 660),
      lesson(2, weekday: 2, start: 480, end: 540),
      lesson(3, weekday: 1),
    ]);
    expect(map.keys.toSet(), {1, 2});
    expect(map[2]!.map((l) => l.id), [2, 1]);
  });
}
