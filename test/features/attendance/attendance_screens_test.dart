import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/dates.dart';
import 'package:smart_prof/core/utilities/school_year.dart';
import 'package:smart_prof/features/attendance/models/attendance.dart';
import 'package:smart_prof/features/students/models/student.dart';

import '../../support/app_harness.dart';

String _counter(WidgetTester tester, AttendanceStatus status) =>
    tester.widget<Text>(find.byKey(Key('count-${status.code}'))).data!;

Future<TestApp> _classWithThreeStudents() async {
  final app = TestApp();
  final classroom = await app.addClassroom();
  await app.addStudent(classroom.id, 'Barry', 'Aly');
  await app.addStudent(classroom.id, 'Camara', 'Bintou', sex: Sex.female);
  await app.addStudent(classroom.id, 'Diallo', 'Omar');
  return app;
}

void main() {
  testWidgets('faire l’appel : signaler une absence et un retard', (
    tester,
  ) async {
    final app = await _classWithThreeStudents();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    expect(find.text('Appel pas encore fait aujourd’hui'), findsOneWidget);

    await tapAndSettle(tester, find.text('Faire l’appel'));
    expect(find.text('BARRY Aly'), findsOneWidget);
    expect(_counter(tester, AttendanceStatus.present), 'P 3');

    // Camara (élève 2) absente avec motif, Diallo (élève 3) en retard.
    await tapAndSettle(tester, find.byKey(const Key('status-2-absent')));
    await tester.enterText(find.byKey(const Key('reason-2')), 'Malade');
    await tapAndSettle(tester, find.byKey(const Key('status-3-late')));
    expect(_counter(tester, AttendanceStatus.present), 'P 1');
    expect(_counter(tester, AttendanceStatus.absent), 'A 1');
    expect(_counter(tester, AttendanceStatus.late), 'R 1');

    await tapAndSettle(tester, find.byKey(const Key('call-save')));

    expect(app.attendance.records.length, 3);
    final byStudent = {for (final r in app.attendance.records) r.studentId: r};
    expect(byStudent[1]!.status, AttendanceStatus.present);
    expect(byStudent[2]!.status, AttendanceStatus.absent);
    expect(byStudent[2]!.reason, 'Malade');
    expect(byStudent[3]!.status, AttendanceStatus.late);
    expect(
      find.text('Appel enregistré : 2 présents, 1 absent.'),
      findsOneWidget,
    );
    expect(find.text('Appel fait : 1 absent, 1 en retard'), findsOneWidget);
  });

  testWidgets('rouvrir un appel le met à jour sans doublon', (tester) async {
    final app = await _classWithThreeStudents();
    final today = dateOnly(DateTime.now());
    for (final id in [1, 2, 3]) {
      app.attendance.add(
        classroomId: 1,
        studentId: id,
        date: today,
        status: id == 2 ? AttendanceStatus.absent : AttendanceStatus.present,
      );
    }
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    await tapAndSettle(tester, find.text('Modifier'));

    expect(find.text('Mettre à jour'), findsOneWidget);
    expect(_counter(tester, AttendanceStatus.absent), 'A 1');
    await tapAndSettle(tester, find.byKey(const Key('status-2-excused')));
    await tapAndSettle(tester, find.byKey(const Key('call-save')));

    expect(app.attendance.records.length, 3);
    expect(
      app.attendance.records.firstWhere((r) => r.studentId == 2).status,
      AttendanceStatus.excused,
    );
  });

  testWidgets('quitter un appel modifié demande confirmation', (tester) async {
    final app = await _classWithThreeStudents();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    await tapAndSettle(tester, find.text('Faire l’appel'));

    await tapAndSettle(tester, find.byKey(const Key('status-1-absent')));
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);

    // « Annuler » : on reste, les modifications sont conservées.
    await tapAndSettle(tester, find.text('Annuler'));
    expect(find.byKey(const Key('call-save')), findsOneWidget);
    expect(_counter(tester, AttendanceStatus.absent), 'A 1');

    await tapAndSettle(tester, find.byType(BackButton));
    await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Quitter'));
    expect(find.text('Appel du jour'), findsOneWidget);
    expect(app.attendance.records, isEmpty);
  });

  testWidgets('une classe sans élève ne propose pas d’appel', (tester) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    expect(
      find.text('Aucun élève : ajoutez des élèves pour faire l’appel'),
      findsOneWidget,
    );
    expect(find.text('Faire l’appel'), findsNothing);
  });

  testWidgets('l’accueil affiche la présence du jour', (tester) async {
    final app = await _classWithThreeStudents();
    final today = dateOnly(DateTime.now());
    app.attendance
      ..add(
        classroomId: 1,
        studentId: 1,
        date: today,
        status: AttendanceStatus.present,
      )
      ..add(
        classroomId: 1,
        studentId: 2,
        date: today,
        status: AttendanceStatus.absent,
      );
    await pumpApp(tester, app);

    expect(find.text('50,0 %'), findsOneWidget);
    expect(find.text('Présence aujourd’hui'), findsOneWidget);
    expect(find.text('Élèves (2 G, 1 F)'), findsOneWidget);
  });

  testWidgets('le rapport annuel calcule le taux de présence', (tester) async {
    final app = await _classWithThreeStudents();
    final startYear = int.parse(schoolYearFor(DateTime.now()).substring(0, 4));
    final day = DateTime(startYear, 10, 15);
    app.attendance
      ..add(
        classroomId: 1,
        studentId: 1,
        date: day,
        status: AttendanceStatus.present,
      )
      ..add(
        classroomId: 1,
        studentId: 2,
        date: day,
        status: AttendanceStatus.present,
      )
      ..add(
        classroomId: 1,
        studentId: 3,
        date: day,
        status: AttendanceStatus.absent,
      );
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    await tapAndSettle(tester, find.text('Rapports de présences'));

    await tapAndSettle(tester, find.text('Année'));
    expect(find.text('Taux de présence : 66,7 %'), findsOneWidget);
    expect(find.text('DIALLO Omar'), findsOneWidget);
  });

  testWidgets('l’historique liste les appels avec leurs absents', (
    tester,
  ) async {
    final app = await _classWithThreeStudents();
    final today = dateOnly(DateTime.now());
    app.attendance
      ..add(
        classroomId: 1,
        studentId: 1,
        date: today,
        status: AttendanceStatus.present,
      )
      ..add(
        classroomId: 1,
        studentId: 2,
        date: today,
        status: AttendanceStatus.absent,
        reason: 'Voyage',
      );
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Suivi'));
    await tapAndSettle(tester, find.text('Historique des présences'));

    expect(
      find.textContaining('CAMARA Bintou — Absent (Voyage)'),
      findsOneWidget,
    );
    expect(find.textContaining('1/2 présents'), findsOneWidget);
  });
}
