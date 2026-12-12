import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_prof/core/router/routes.dart';
import 'package:smart_prof/core/utilities/dates.dart';
import 'package:smart_prof/features/classrooms/widgets/classroom_card.dart';
import 'package:smart_prof/features/schedule/models/calendar_event.dart';

import '../../support/app_harness.dart';

Future<void> _openTracking(WidgetTester tester, String tile) async {
  await tapAndSettle(tester, navDestination('Suivi'));
  await tapAndSettle(tester, find.byKey(Key(tile)));
}

/// Ouvre une adresse précise : le calendrier sur un jour fixe, par exemple.
Future<void> _go(WidgetTester tester, String location) async {
  final context = tester.element(find.byType(NavigationBar));
  unawaited(GoRouter.of(context).push(location));
  await tester.pumpAndSettle();
}

/// Laisse disparaître les messages qui recouvrent le bas de l'écran.
Future<void> _clearMessages(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

Finder _inDialog(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

void main() {
  testWidgets('emploi du temps : ajouter un cours', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');

    expect(
      _text(tester, 'timetable-summary'),
      'Aucun cours dans l’emploi du temps.',
    );
    expect(find.byKey(const Key('day-empty-1')), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('add-lesson-1')));
    expect(find.text('Nouveau cours'), findsWidgets);
    // Une seule classe : elle est choisie d'office ; le lundi vient du bouton.
    await tester.enterText(
      find.byKey(const Key('lesson-title')),
      '  Mathématiques ',
    );
    await tester.enterText(find.byKey(const Key('lesson-room')), 'Salle 4');
    expect(_text(tester, 'lesson-duration'), 'Durée : 1 h');
    await tapAndSettle(tester, find.byKey(const Key('lesson-save')));

    final lesson = app.schedule.lessonRows.values.single;
    expect(lesson.title, 'Mathématiques');
    expect(lesson.classroomId, classroom.id);
    expect(
      (lesson.weekday, lesson.startMinutes, lesson.endMinutes),
      (1, 480, 540),
    );
    expect(lesson.room, 'Salle 4');

    expect(find.text('Cours ajouté.'), findsOneWidget);
    expect(find.byKey(Key('lesson-${lesson.id}')), findsOneWidget);
    expect(
      find.text('08:00 – 09:00 • Classe 7ème A • salle Salle 4'),
      findsOneWidget,
    );
    expect(
      _text(tester, 'timetable-summary'),
      '1 cours par semaine, 1 h au total.',
    );
    expect(find.byKey(const Key('day-empty-1')), findsNothing);
    expect(find.byKey(const Key('day-empty-2')), findsOneWidget);
  });

  testWidgets('un titre vide est refusé avant d’écrire', (tester) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');
    await tapAndSettle(tester, find.byKey(const Key('lesson-add')));

    await tapAndSettle(tester, find.byKey(const Key('lesson-save')));
    expect(
      find.text('Saisissez la matière ou le titre du cours.'),
      findsOneWidget,
    );
    expect(app.schedule.lessonRows, isEmpty);
  });

  testWidgets(
    'un cours en conflit est refusé avec le détail, puis accepté un autre jour',
    (tester) async {
      final app = TestApp();
      final classroom = await app.addClassroom();
      await app.schedule.addLesson(classroom.id, 'Mathématiques');
      await pumpApp(tester, app);
      await _openTracking(tester, 'tracking-timetable');

      await tapAndSettle(tester, find.byKey(const Key('add-lesson-1')));
      await tester.enterText(find.byKey(const Key('lesson-title')), 'Français');
      await tapAndSettle(tester, find.byKey(const Key('lesson-save')));

      expect(
        find.descendant(
          of: find.byKey(const Key('lesson-error')),
          matching: find.text(
            'Conflit d’horaire : « Mathématiques » (classe 7ème A) occupe déjà '
            'le lundi de 08:00 à 09:00.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        app.schedule.lessonRows.length,
        1,
        reason: 'rien n’est enregistré',
      );

      // Le même horaire un autre jour est possible.
      await tapAndSettle(tester, find.byKey(const Key('lesson-weekday')));
      await tapAndSettle(tester, find.text('Mardi').last);
      await tapAndSettle(tester, find.byKey(const Key('lesson-save')));
      expect(app.schedule.lessonRows.length, 2);
      expect(
        app.schedule.lessonRows.values.map((l) => (l.title, l.weekday)),
        containsAll([('Mathématiques', 1), ('Français', 2)]),
      );
      expect(find.byKey(const Key('lesson-error')), findsNothing);
    },
  );

  testWidgets('modifier un cours, puis le supprimer après confirmation', (
    tester,
  ) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final lesson = await app.schedule.addLesson(classroom.id, 'Maths');
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');

    await tapAndSettle(tester, find.byKey(Key('lesson-${lesson.id}')));
    expect(find.text('Modifier le cours'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Maths'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('lesson-title')),
      'Mathématiques',
    );
    await tapAndSettle(tester, find.byKey(const Key('lesson-save')));
    expect(app.schedule.lessonRows[lesson.id]!.title, 'Mathématiques');
    expect(find.text('Cours modifié.'), findsOneWidget);
    expect(find.text('Mathématiques'), findsOneWidget);

    await _clearMessages(tester);
    await tapAndSettle(tester, find.byKey(Key('lesson-menu-${lesson.id}')));
    await tapAndSettle(tester, find.text('Supprimer'));
    expect(find.text('Supprimer le cours ?'), findsOneWidget);

    // Annuler ne supprime rien.
    await tapAndSettle(tester, find.text('Annuler'));
    expect(app.schedule.lessonRows, hasLength(1));

    await tapAndSettle(tester, find.byKey(Key('lesson-menu-${lesson.id}')));
    await tapAndSettle(tester, find.text('Supprimer'));
    await tapAndSettle(tester, _inDialog('Supprimer'));
    expect(app.schedule.lessonRows, isEmpty);
    expect(find.text('Cours supprimé.'), findsOneWidget);
    expect(find.byKey(Key('lesson-${lesson.id}')), findsNothing);
  });

  testWidgets('le filtre par classe n’affiche que ses cours', (tester) async {
    final app = TestApp();
    final a = await app.addClassroom('7ème A');
    final b = await app.addClassroom('7ème B');
    await app.schedule.addLesson(a.id, 'Maths A');
    await app.schedule.addLesson(b.id, 'Maths B', start: 600, end: 660);
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');

    expect(find.text('Maths A'), findsOneWidget);
    expect(find.text('Maths B'), findsOneWidget);
    expect(
      _text(tester, 'timetable-summary'),
      '2 cours par semaine, 2 h au total.',
    );

    await tapAndSettle(tester, find.byKey(Key('timetable-class-${b.id}')));
    expect(find.text('Maths A'), findsNothing);
    expect(find.text('Maths B'), findsOneWidget);
    expect(
      _text(tester, 'timetable-summary'),
      '1 cours par semaine, 1 h au total.',
    );

    await tapAndSettle(tester, find.byKey(const Key('timetable-all')));
    expect(find.text('Maths A'), findsOneWidget);
  });

  testWidgets('avec deux classes, il faut choisir la classe du cours', (
    tester,
  ) async {
    final app = TestApp();
    await app.addClassroom('7ème A');
    await app.addClassroom('7ème B');
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');
    await tapAndSettle(tester, find.byKey(const Key('lesson-add')));

    await tester.enterText(find.byKey(const Key('lesson-title')), 'Maths');
    await tapAndSettle(tester, find.byKey(const Key('lesson-save')));
    expect(find.text('Choisissez une classe.'), findsOneWidget);
    expect(app.schedule.lessonRows, isEmpty);
  });

  testWidgets('les matières de la classe remplissent le titre', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final subject = await app.grades.addSubject(
      classroom.id,
      'Physique-Chimie',
    );
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-timetable');
    await tapAndSettle(tester, find.byKey(const Key('lesson-add')));

    await tapAndSettle(tester, find.byKey(Key('lesson-subject-${subject.id}')));
    expect(
      find.widgetWithText(TextFormField, 'Physique-Chimie'),
      findsOneWidget,
    );
  });

  testWidgets('la fiche d’une classe mène à son emploi du temps', (
    tester,
  ) async {
    final app = TestApp();
    final a = await app.addClassroom('7ème A');
    await app.addClassroom('7ème B');
    await app.schedule.addLesson(a.id, 'Maths A');
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Classes'));
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(ClassroomCard),
        matching: find.text('7ème A'),
      ),
    );
    await tapAndSettle(tester, find.byKey(const Key('classroom-timetable')));
    expect(find.text('Emploi du temps'), findsWidgets);
    expect(find.text('Maths A'), findsOneWidget);
    // La classe est déjà choisie.
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(Key('timetable-class-${a.id}')))
          .selected,
      isTrue,
    );
  });

  group('calendrier', () {
    testWidgets('s’ouvre sur aujourd’hui et permet de changer de mois', (
      tester,
    ) async {
      final app = TestApp();
      await pumpApp(tester, app);
      await _openTracking(tester, 'tracking-calendar');

      final today = DateTime.now();
      expect(
        _text(tester, 'calendar-month'),
        formatMonthYear(today.year, today.month),
      );
      expect(
        _text(tester, 'agenda-title'),
        capitalizeFirst(formatLongDate(today)),
      );
      expect(find.byKey(const Key('agenda-empty')), findsOneWidget);

      await tapAndSettle(tester, find.byKey(const Key('calendar-next')));
      final next = DateTime(today.year, today.month + 1);
      expect(
        _text(tester, 'calendar-month'),
        formatMonthYear(next.year, next.month),
      );
      expect(
        _text(tester, 'agenda-title'),
        capitalizeFirst(formatLongDate(next)),
      );

      await tapAndSettle(tester, find.byKey(const Key('calendar-prev')));
      await tapAndSettle(tester, find.byKey(const Key('calendar-prev')));
      final previous = DateTime(today.year, today.month - 1);
      expect(
        _text(tester, 'calendar-month'),
        formatMonthYear(previous.year, previous.month),
      );

      await tapAndSettle(tester, find.byKey(const Key('calendar-today')));
      expect(
        _text(tester, 'calendar-month'),
        formatMonthYear(today.year, today.month),
      );
      expect(
        _text(tester, 'agenda-title'),
        capitalizeFirst(formatLongDate(today)),
      );
    });

    testWidgets(
      'affiche cours, événements, points et chevauchements d’un jour',
      (tester) async {
        final app = TestApp();
        final classroom = await app.addClassroom();
        await app.schedule.addLesson(classroom.id, 'Maths');
        await app.schedule.addEvent(
          'Réunion pédagogique',
          DateTime(2026, 9, 7),
          from: 510,
          to: 570,
        );
        await app.schedule.addEvent(
          'Vacances',
          DateTime(2026, 9, 7),
          end: DateTime(2026, 9, 11),
          category: EventCategory.holiday,
        );
        await pumpApp(tester, app);
        await _go(tester, Routes.calendarOn(isoDay: '2026-09-07'));

        expect(_text(tester, 'calendar-month'), 'Septembre 2026');
        expect(_text(tester, 'agenda-title'), 'Lundi 7 septembre 2026');
        expect(find.text('Vacances (toute la journée)'), findsOneWidget);
        expect(find.text('08:00 – 09:00  Maths'), findsOneWidget);
        expect(find.text('08:30 – 09:30  Réunion pédagogique'), findsOneWidget);
        expect(
          find.textContaining('Chevauche l’événement « Réunion pédagogique »'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Chevauche le cours « Maths »'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('event-dot-2026-09-07')), findsOneWidget);
        expect(find.byKey(const Key('event-dot-2026-09-11')), findsOneWidget);
        expect(find.byKey(const Key('event-dot-2026-09-12')), findsNothing);

        // Mercredi : seulement les vacances ; le cours est le lundi.
        await tapAndSettle(tester, find.byKey(const Key('day-2026-09-09')));
        expect(_text(tester, 'agenda-title'), 'Mercredi 9 septembre 2026');
        expect(find.text('Vacances (toute la journée)'), findsOneWidget);
        expect(find.text('08:00 – 09:00  Maths'), findsNothing);

        // Samedi 12 : rien.
        await tapAndSettle(tester, find.byKey(const Key('day-2026-09-12')));
        expect(find.byKey(const Key('agenda-empty')), findsOneWidget);
      },
    );

    testWidgets(
      'ajouter un événement d’une journée, le modifier, le supprimer',
      (tester) async {
        final app = TestApp();
        await pumpApp(tester, app);
        await _go(tester, Routes.calendarOn(isoDay: '2026-09-07'));

        await tapAndSettle(tester, find.byKey(const Key('event-add')));
        expect(find.text('Nouvel événement'), findsWidgets);
        await tapAndSettle(tester, find.byKey(const Key('event-save')));
        expect(find.text('Saisissez le titre de l’événement.'), findsOneWidget);
        expect(app.schedule.eventRows, isEmpty);

        await tester.enterText(
          find.byKey(const Key('event-title')),
          'Réunion des parents',
        );
        await tapAndSettle(tester, find.byKey(const Key('event-save')));

        final event = app.schedule.eventRows.values.single;
        expect(event.title, 'Réunion des parents');
        expect(event.startDate, DateTime(2026, 9, 7));
        expect(event.allDay, isTrue);
        expect(event.multiDay, isFalse);
        expect(find.text('Événement ajouté.'), findsOneWidget);
        expect(
          find.text('Réunion des parents (toute la journée)'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('event-dot-2026-09-07')), findsOneWidget);

        await tapAndSettle(tester, find.byKey(Key('agenda-event-${event.id}')));
        expect(find.text('Modifier l’événement'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('event-title')),
          'Conseil de classe',
        );
        await tapAndSettle(tester, find.byKey(const Key('event-save')));
        expect(app.schedule.eventRows[event.id]!.title, 'Conseil de classe');

        await _clearMessages(tester);
        await tapAndSettle(tester, find.byKey(Key('agenda-event-${event.id}')));
        await tapAndSettle(tester, find.byKey(const Key('event-delete')));
        expect(find.text('Supprimer l’événement ?'), findsOneWidget);
        await tapAndSettle(tester, find.text('Annuler'));
        expect(app.schedule.eventRows, hasLength(1));

        await tapAndSettle(tester, find.byKey(const Key('event-delete')));
        await tapAndSettle(tester, _inDialog('Supprimer'));
        expect(app.schedule.eventRows, isEmpty);
        expect(find.byKey(const Key('agenda-empty')), findsOneWidget);
        expect(find.byKey(const Key('event-dot-2026-09-07')), findsNothing);
      },
    );

    testWidgets('un événement sur plusieurs jours', (tester) async {
      final app = TestApp();
      await pumpApp(tester, app);
      await _go(tester, Routes.newEventOn(isoDay: '2026-09-07'));

      await tester.enterText(
        find.byKey(const Key('event-title')),
        'Vacances de la Toussaint',
      );
      await tapAndSettle(tester, find.byKey(const Key('event-multiday')));
      expect(find.byKey(const Key('event-end-date')), findsOneWidget);
      expect(find.byKey(const Key('event-allday')), findsNothing);
      await tapAndSettle(tester, find.byKey(const Key('event-save')));

      final event = app.schedule.eventRows.values.single;
      expect(event.multiDay, isTrue);
      expect(event.startDate, DateTime(2026, 9, 7));
      expect(event.endDate, DateTime(2026, 9, 8));
      expect(event.allDay, isTrue);
    });

    testWidgets(
      'un événement à heure fixe qui chevauche un cours demande confirmation',
      (tester) async {
        final app = TestApp();
        final classroom = await app.addClassroom();
        await app.schedule.addLesson(classroom.id, 'Maths');
        await pumpApp(tester, app);
        await _go(tester, Routes.newEventOn(isoDay: '2026-09-07'));

        await tester.enterText(find.byKey(const Key('event-title')), 'Réunion');
        await tapAndSettle(tester, find.byKey(const Key('event-allday')));
        expect(find.byKey(const Key('event-start-time')), findsOneWidget);
        await tapAndSettle(tester, find.byKey(const Key('event-save')));

        expect(find.text('Chevauchement d’horaires'), findsOneWidget);
        expect(
          find.textContaining(
            'le cours « Maths » (classe 7ème A, 08:00 – 09:00)',
          ),
          findsOneWidget,
        );

        // Annuler : rien n'est enregistré.
        await tapAndSettle(
          tester,
          find.byKey(const Key('event-conflict-cancel')),
        );
        expect(app.schedule.eventRows, isEmpty);
        expect(find.byKey(const Key('event-save')), findsOneWidget);

        // Confirmer : l'enseignant garde le dernier mot.
        await tapAndSettle(tester, find.byKey(const Key('event-save')));
        await tapAndSettle(
          tester,
          find.byKey(const Key('event-conflict-confirm')),
        );
        final event = app.schedule.eventRows.values.single;
        expect((event.startMinutes, event.endMinutes), (480, 540));
      },
    );

    testWidgets('un événement rattaché à une classe', (tester) async {
      final app = TestApp();
      final classroom = await app.addClassroom();
      await app.addClassroom('7ème B');
      await pumpApp(tester, app);
      await _go(tester, Routes.calendarOn(isoDay: '2026-09-07'));
      await tapAndSettle(tester, find.byKey(const Key('event-add')));

      await tester.enterText(
        find.byKey(const Key('event-title')),
        'Composition',
      );
      await tapAndSettle(tester, find.byKey(const Key('event-classroom')));
      await tapAndSettle(
        tester,
        find.text('7ème A (${classroom.schoolYear})').last,
      );
      await tapAndSettle(tester, find.byKey(const Key('event-save')));

      expect(app.schedule.eventRows.values.single.classroomId, classroom.id);
      expect(find.textContaining('classe 7ème A'), findsOneWidget);
    });
  });
}
