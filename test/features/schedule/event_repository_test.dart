import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:smart_prof/features/schedule/models/calendar_event.dart';
import 'package:smart_prof/features/schedule/services/event_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/seed.dart';
import '../../support/test_database.dart';

Matcher _refused(String part) => throwsA(
  isA<AppException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  late Database db;
  late EventRepository events;
  late int classA;

  setUp(() async {
    db = await openTestDatabase();
    events = EventRepository(db);
    classA = (await seedClassroom(db)).id;
  });

  tearDown(() async => db.close());

  final day = DateTime(2026, 9, 7);

  EventDraft draft({
    String title = 'Réunion de rentrée',
    EventCategory category = EventCategory.meeting,
    DateTime? start,
    DateTime? end,
    int? from,
    int? to,
    int? classroom,
    String? description,
  }) => EventDraft(
    title: title,
    category: category,
    startDate: start ?? day,
    endDate: end ?? start ?? day,
    startMinutes: from,
    endMinutes: to,
    classroomId: classroom,
    description: description,
  );

  test('crée un événement d’une journée entière', () async {
    final created = await events.create(
      draft(description: '  Salle des profs  '),
    );
    expect(created.allDay, isTrue);
    expect(created.multiDay, isFalse);
    expect(created.category, EventCategory.meeting);
    expect(created.description, 'Salle des profs');
    expect(created.startDate, day);
    expect(created.classroomId, isNull);
  });

  test('crée un événement à heure fixe, lié à une classe', () async {
    final created = await events.create(
      draft(
        title: 'Composition',
        category: EventCategory.exam,
        from: 480,
        to: 600,
        classroom: classA,
      ),
    );
    expect(created.allDay, isFalse);
    expect(created.startMinutes, 480);
    expect(created.endMinutes, 600);
    expect(created.classroomId, classA);
    expect(created.category, EventCategory.exam);
  });

  test('crée un événement sur plusieurs jours', () async {
    final created = await events.create(
      draft(
        title: 'Vacances de Noël',
        category: EventCategory.holiday,
        start: DateTime(2026, 12, 21),
        end: DateTime(2027, 1, 3),
      ),
    );
    expect(created.multiDay, isTrue);
    expect(created.occursOn(DateTime(2026, 12, 31)), isTrue);
    expect(created.occursOn(DateTime(2027, 1, 3)), isTrue);
    expect(created.occursOn(DateTime(2027, 1, 4)), isFalse);
    expect(created.occursOn(DateTime(2026, 12, 20)), isFalse);
  });

  test('fetchAll trie par date puis par heure', () async {
    await events.create(draft(title: 'C', start: DateTime(2026, 10, 1)));
    await events.create(draft(title: 'B', from: 600, to: 660));
    await events.create(draft(title: 'A', from: 480, to: 540));
    expect((await events.fetchAll()).map((e) => e.title), ['A', 'B', 'C']);
  });

  test('modifie un événement', () async {
    final created = await events.create(draft());
    final updated = await events.update(
      created.id,
      draft(
        title: 'Réunion déplacée',
        start: DateTime(2026, 9, 8),
        from: 540,
        to: 600,
      ),
    );
    expect(updated.title, 'Réunion déplacée');
    expect(updated.startDate, DateTime(2026, 9, 8));
    expect(updated.startMinutes, 540);
    expect((await events.fetchAll()), hasLength(1));
  });

  test('supprime un événement', () async {
    final created = await events.create(draft());
    await events.delete(created.id);
    expect(await events.find(created.id), isNull);
    await expectLater(events.delete(created.id), _refused('n’existe plus'));
  });

  group('validation', () {
    test('titre obligatoire', () async {
      await expectLater(events.create(draft(title: ' ')), _refused('titre'));
    });

    test('fin avant début', () async {
      await expectLater(
        events.create(
          draft(start: DateTime(2026, 9, 10), end: DateTime(2026, 9, 9)),
        ),
        _refused('date de fin'),
      );
    });

    test('plus d’un an', () async {
      await expectLater(
        events.create(
          draft(start: DateTime(2026, 9, 1), end: DateTime(2027, 9, 5)),
        ),
        _refused('plus d’un an'),
      );
    });

    test('heure sur plusieurs jours : refusé', () async {
      await expectLater(
        events.create(
          draft(
            start: DateTime(2026, 9, 7),
            end: DateTime(2026, 9, 8),
            from: 480,
            to: 540,
          ),
        ),
        _refused('plusieurs jours'),
      );
    });

    test('une seule des deux heures : refusé', () async {
      await expectLater(events.create(draft(from: 480)), _refused('début et'));
      await expectLater(events.create(draft(to: 540)), _refused('début et'));
    });

    test('fin avant début dans la journée : refusé', () async {
      await expectLater(
        events.create(draft(from: 600, to: 540)),
        _refused('après l’heure de début'),
      );
    });

    test('classe inexistante', () async {
      await expectLater(
        events.create(draft(classroom: 999)),
        _refused('classe n’existe plus'),
      );
    });

    test('modifier un événement qui n’existe plus', () async {
      await expectLater(events.update(999, draft()), _refused('n’existe plus'));
    });

    test('la base refuse une catégorie inconnue (CHECK)', () async {
      await expectLater(
        db.insert('calendar_events', {
          'title': 'X',
          'category': 'inconnue',
          'start_date': '2026-09-07',
          'end_date': '2026-09-07',
          'created_at': 'x',
          'updated_at': 'x',
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  test(
    'supprimer une classe supprime ses événements mais pas les généraux',
    () async {
      await events.create(draft(title: 'De classe', classroom: classA));
      await events.create(draft(title: 'Général'));
      await SqliteClassroomRepository(db).delete(classA);
      expect((await events.fetchAll()).map((e) => e.title), ['Général']);
    },
  );
}
