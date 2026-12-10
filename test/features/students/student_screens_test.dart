import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/classrooms/widgets/classroom_card.dart';
import 'package:smart_prof/features/students/models/student.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('ajouter un élève : validation puis enregistrement', (
    tester,
  ) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Élèves'));
    expect(find.text('Aucun élève'), findsOneWidget);

    await tapAndSettle(tester, find.text('Nouvel élève'));
    await tapAndSettle(tester, find.byKey(const Key('student-save')));
    expect(find.text('Saisissez le nom de l’élève.'), findsOneWidget);
    expect(find.text('Saisissez le prénom de l’élève.'), findsOneWidget);
    expect(find.text('Choisissez garçon ou fille.'), findsOneWidget);
    expect(app.students.count, 0);

    await tester.enterText(
      find.byKey(const Key('student-last-name')),
      'diallo',
    );
    await tester.enterText(
      find.byKey(const Key('student-first-name')),
      'mamadou alpha',
    );
    await tapAndSettle(tester, find.text('Garçon'));
    await tapAndSettle(tester, find.byKey(const Key('student-save')));

    expect(app.students.count, 1);
    final saved = app.students.all.single;
    expect(saved.fullName, 'DIALLO Mamadou Alpha');
    expect(saved.sex, Sex.male);
    expect(find.text('Élève ajouté.'), findsOneWidget);
    expect(find.text('DIALLO Mamadou Alpha'), findsOneWidget);
  });

  testWidgets('un matricule déjà pris est refusé avec un message clair', (
    tester,
  ) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await app.addStudent(classroom.id, 'Barry', 'Aly', matricule: 'A1');
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Élèves'));
    await tapAndSettle(tester, find.text('Nouvel élève'));

    await tester.enterText(find.byKey(const Key('student-last-name')), 'Sow');
    await tester.enterText(find.byKey(const Key('student-first-name')), 'Omar');
    await tapAndSettle(tester, find.text('Garçon'));
    await tester.enterText(find.byKey(const Key('student-matricule')), 'a1');
    await tapAndSettle(tester, find.byKey(const Key('student-save')));

    expect(
      find.text('Ce matricule est déjà attribué à un autre élève.'),
      findsOneWidget,
    );
    expect(app.students.count, 1);
  });

  testWidgets('recherche, archivage, restauration et suppression', (
    tester,
  ) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await app.addStudent(classroom.id, 'Barry', 'Aly');
    await app.addStudent(classroom.id, 'Camara', 'Bintou', sex: Sex.female);
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Élèves'));

    expect(find.text('2 élèves • 1 garçon • 1 fille'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('student-search')), 'bintou');
    await tester.pumpAndSettle();
    expect(find.text('CAMARA Bintou'), findsOneWidget);
    expect(find.text('BARRY Aly'), findsNothing);
    await tester.enterText(find.byKey(const Key('student-search')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Aucun résultat'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('student-search')), '');
    await tester.pumpAndSettle();

    // Archivage avec confirmation.
    await tapAndSettle(tester, find.text('BARRY Aly'));
    await tapAndSettle(tester, find.byTooltip('Plus d’actions'));
    await tapAndSettle(tester, find.text('Archiver'));
    await tapAndSettle(tester, find.text('Annuler'));
    expect(app.students.all.first.isArchived, isFalse);
    await tapAndSettle(tester, find.byTooltip('Plus d’actions'));
    await tapAndSettle(tester, find.text('Archiver'));
    await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Archiver'));
    expect(find.text('Élève archivé.'), findsOneWidget);
    expect(find.textContaining('Archivé le'), findsOneWidget);

    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.text('BARRY Aly'), findsNothing);
    await tapAndSettle(tester, find.text('Archivés'));
    expect(find.text('BARRY Aly'), findsOneWidget);

    // Restauration.
    await tapAndSettle(tester, find.text('BARRY Aly'));
    await tapAndSettle(tester, find.byTooltip('Plus d’actions'));
    await tapAndSettle(tester, find.text('Restaurer'));
    expect(find.text('Élève restauré.'), findsOneWidget);

    // Suppression avec confirmation.
    await tapAndSettle(tester, find.byTooltip('Plus d’actions'));
    await tapAndSettle(tester, find.text('Supprimer'));
    await tapAndSettle(tester, find.text('Annuler'));
    expect(app.students.count, 2);
    await tapAndSettle(tester, find.byTooltip('Plus d’actions'));
    await tapAndSettle(tester, find.text('Supprimer'));
    await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(app.students.count, 1);
    expect(find.text('Élève supprimé.'), findsOneWidget);
  });

  testWidgets('la fiche affiche les informations saisies', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final student = await app.addStudent(
      classroom.id,
      'Barry',
      'Aly',
      matricule: 'B-12',
    );
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Élèves'));
    await tapAndSettle(tester, find.text('BARRY Aly'));

    expect(find.text('Matricule B-12'), findsOneWidget);
    expect(find.text('Aucun appel enregistré pour cet élève.'), findsOneWidget);
    expect(find.text('Non renseigné'), findsWidgets);
    await tapAndSettle(tester, find.byTooltip('Modifier'));
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('student-last-name')))
          .controller!
          .text,
      student.lastName,
    );
  });

  testWidgets('ajouter puis retirer une photo', (tester) async {
    final app = TestApp()..pickedPhoto = Uint8List.fromList([1, 2, 3]);
    await app.addClassroom();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Élèves'));
    await tapAndSettle(tester, find.text('Nouvel élève'));

    expect(find.text('Ajouter une photo'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('student-photo-pick')));
    expect(app.photos.saved, ['photo_1.png']);
    expect(find.text('Changer'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('student-photo-remove')));
    expect(app.photos.deleted, ['photo_1.png']);
    expect(find.text('Ajouter une photo'), findsOneWidget);

    // L'utilisateur annule le sélecteur : rien ne change.
    app.pickedPhoto = null;
    await tapAndSettle(tester, find.byKey(const Key('student-photo-pick')));
    expect(app.photos.saved.length, 1);
    expect(find.text('Ajouter une photo'), findsOneWidget);
  });

  testWidgets('sans classe, le formulaire invite à en créer une', (
    tester,
  ) async {
    await pumpApp(tester, TestApp());
    await tapAndSettle(tester, navDestination('Élèves'));
    expect(find.text('Créez d’abord une classe'), findsOneWidget);
    expect(find.text('Nouvel élève'), findsNothing);
  });

  testWidgets('la fiche de classe montre les effectifs', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await app.addStudent(classroom.id, 'Barry', 'Aly');
    await app.addStudent(classroom.id, 'Camara', 'Bintou', sex: Sex.female);
    await app.addStudent(classroom.id, 'Diallo', 'Omar');
    await pumpApp(tester, app);

    // L'accueil montre aussi la classe dans « Appels à faire aujourd’hui ».
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(ClassroomCard),
        matching: find.text('7ème A'),
      ),
    );
    expect(find.text('3 élèves • 2 garçons • 1 fille'), findsOneWidget);
    await tapAndSettle(tester, find.text('Voir les élèves'));
    expect(find.text('Élèves • 7ème A'), findsOneWidget);
    expect(find.text('CAMARA Bintou'), findsOneWidget);
  });
}
