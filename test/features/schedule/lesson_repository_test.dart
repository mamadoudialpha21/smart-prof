import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:smart_prof/features/classrooms/services/classroom_repository.dart';
import 'package:smart_prof/features/schedule/models/calendar_event.dart';
import 'package:smart_prof/features/schedule/models/lesson.dart';
import 'package:smart_prof/features/schedule/services/event_repository.dart';
import 'package:smart_prof/features/schedule/services/lesson_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/seed.dart';
import '../../support/test_database.dart';

Matcher _refused(String part) => throwsA(
  isA<AppException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  late Database db;
  late LessonRepository lessons;
  late int classA;
  late int classB;

  setUp(() async {
    db = await openTestDatabase();
    lessons = LessonRepository(db);
    classA = (await seedClassroom(db)).id;
    classB = (await seedClassroom(db, name: '7ème B')).id;
  });

  tearDown(() async => db.close());

  LessonDraft draft({
    int? classroom,
    String title = 'Mathématiques',
    int weekday = 1,
    int start = 480,
    int end = 540,
    String? room,
    String? note,
  }) => LessonDraft(
    classroomId: classroom ?? classA,
    title: title,
    weekday: weekday,
    startMinutes: start,
    endMinutes: end,
    room: room,
    note: note,
  );

  test('crée et relit un cours', () async {
    final created = await lessons.create(
      draft(title: '  Mathématiques   7  ', room: ' Salle 2 ', note: ''),
    );
    expect(created.title, 'Mathématiques 7');
    expect(created.room, 'Salle 2');
    expect(created.note, isNull);
    expect(created.durationMinutes, 60);
    final found = await lessons.find(created.id);
    expect(found!.weekday, 1);
    expect(found.startMinutes, 480);
    expect(found.classroomId, classA);
  });

  test('fetchAll trie par jour puis par heure', () async {
    await lessons.create(draft(weekday: 3, start: 480, end: 540));
    await lessons.create(draft(weekday: 1, start: 600, end: 660));
    await lessons.create(draft(weekday: 1, start: 480, end: 540));
    final all = await lessons.fetchAll();
    expect(all.map((l) => (l.weekday, l.startMinutes)), [
      (1, 480),
      (1, 600),
      (3, 480),
    ]);
  });

  group('conflits', () {
    setUp(() async {
      await lessons.create(draft(title: 'Maths', start: 480, end: 540));
    });

    test('même classe, même créneau : refusé avec le détail', () async {
      await expectLater(
        lessons.create(draft(title: 'Français')),
        _refused(
          '« Maths » (classe 7ème A) occupe déjà le lundi de 08:00 à 09:00',
        ),
      );
    });

    test('une autre classe au même moment : refusé aussi', () async {
      await expectLater(
        lessons.create(draft(classroom: classB, title: 'Sciences')),
        _refused('Conflit d’horaire'),
      );
    });

    test('chevauchement partiel des deux côtés', () async {
      await expectLater(
        lessons.create(draft(start: 510, end: 570)),
        _refused('Conflit'),
      );
      await expectLater(
        lessons.create(draft(start: 450, end: 510)),
        _refused('Conflit'),
      );
      await expectLater(
        lessons.create(draft(start: 490, end: 500)),
        _refused('Conflit'),
      );
      await expectLater(
        lessons.create(draft(start: 420, end: 600)),
        _refused('Conflit'),
      );
    });

    test('cours qui se suivent sans se chevaucher : acceptés', () async {
      await lessons.create(draft(title: 'Français', start: 540, end: 600));
      await lessons.create(draft(title: 'Histoire', start: 420, end: 480));
      expect(await lessons.fetchAll(), hasLength(3));
    });

    test('un autre jour au même horaire : accepté', () async {
      await lessons.create(draft(weekday: 2));
      expect(await lessons.fetchAll(), hasLength(2));
    });

    test('rien n’est enregistré quand le cours est refusé', () async {
      await expectLater(
        lessons.create(draft(title: 'Français')),
        throwsA(isA<AppException>()),
      );
      expect(await lessons.fetchAll(), hasLength(1));
    });

    test(
      'modifier un cours sans changer son horaire n’est pas un conflit',
      () async {
        final existing = (await lessons.fetchAll()).single;
        final updated = await lessons.update(
          existing.id,
          draft(title: 'Mathématiques', room: 'B4'),
        );
        expect(updated.title, 'Mathématiques');
        expect(updated.room, 'B4');
        expect(await lessons.fetchAll(), hasLength(1));
      },
    );

    test('déplacer un cours sur un autre : refusé, l’original reste', () async {
      final other = await lessons.create(
        draft(title: 'Français', start: 600, end: 660),
      );
      await expectLater(
        lessons.update(
          other.id,
          draft(title: 'Français', start: 500, end: 560),
        ),
        _refused('« Maths »'),
      );
      expect((await lessons.find(other.id))!.startMinutes, 600);
    });

    test('un cours supprimé libère son créneau', () async {
      final existing = (await lessons.fetchAll()).single;
      await lessons.delete(existing.id);
      await lessons.create(draft(title: 'Français'));
      expect(await lessons.fetchAll(), hasLength(1));
    });
  });

  group('validation', () {
    test('titre vide', () async {
      await expectLater(
        lessons.create(draft(title: '  ')),
        _refused('matière'),
      );
    });

    test('heures incohérentes', () async {
      await expectLater(
        lessons.create(draft(start: 600, end: 540)),
        _refused('après l’heure de début'),
      );
      await expectLater(
        lessons.create(draft(start: 540, end: 540)),
        _refused('après l’heure de début'),
      );
    });

    test('jour invalide', () async {
      await expectLater(lessons.create(draft(weekday: 0)), _refused('jour'));
      await expectLater(lessons.create(draft(weekday: 8)), _refused('jour'));
    });

    test('classe inexistante', () async {
      await expectLater(
        lessons.create(draft(classroom: 9999)),
        _refused('classe n’existe plus'),
      );
    });

    test('modifier ou supprimer un cours qui n’existe plus', () async {
      await expectLater(
        lessons.update(999, draft()),
        _refused('n’existe plus'),
      );
      await expectLater(lessons.delete(999), _refused('n’existe plus'));
    });

    test('la base refuse aussi les valeurs hors limites (CHECK)', () async {
      await expectLater(
        db.insert('lessons', {
          'classroom_id': classA,
          'title': 'X',
          'weekday': 9,
          'start_minutes': 480,
          'end_minutes': 540,
          'created_at': 'x',
          'updated_at': 'x',
        }),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.insert('lessons', {
          'classroom_id': classA,
          'title': 'X',
          'weekday': 1,
          'start_minutes': 540,
          'end_minutes': 480,
          'created_at': 'x',
          'updated_at': 'x',
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  test('supprimer une classe supprime ses cours (cascade)', () async {
    await lessons.create(draft());
    await lessons.create(draft(classroom: classB, start: 600, end: 660));
    await SqliteClassroomRepository(db).delete(classA);
    final left = await lessons.fetchAll();
    expect(left, hasLength(1));
    expect(left.single.classroomId, classB);
  });

  test(
    'l’impact de suppression d’une classe annonce cours et événements',
    () async {
      final classes = SqliteClassroomRepository(db);
      final events = EventRepository(db);
      await lessons.create(draft());
      await lessons.create(draft(start: 600, end: 660));
      await lessons.create(draft(classroom: classB, start: 700, end: 760));
      EventDraft event(String title, int? classroom) => EventDraft(
        title: title,
        category: EventCategory.meeting,
        startDate: DateTime(2026, 9, 7),
        endDate: DateTime(2026, 9, 7),
        classroomId: classroom,
      );
      await events.create(event('Conseil de classe', classA));
      await events.create(event('Réunion générale', null));

      final impact = await classes.impact(classA);
      expect((impact.lessons, impact.events), (2, 1));
      expect(impact.describe(), '2 cours et 1 événement');
      expect(impact.isEmpty, isFalse);
      expect(const ClassroomImpact(lessons: 1).describe(), '1 cours');
      expect(const ClassroomImpact(events: 3).describe(), '3 événements');

      final other = await classes.impact(classB);
      expect((other.lessons, other.events), (1, 0));
    },
  );
}
