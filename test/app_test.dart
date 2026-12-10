import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/school_year.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';

import 'support/app_harness.dart';

ClassroomDraft _draft(String name) => ClassroomDraft(
  name: name,
  level: '7ème année',
  schoolYear: schoolYearFor(DateTime.now()),
);

void main() {
  testWidgets('les cinq sections sont accessibles', (tester) async {
    await pumpApp(tester, TestApp());

    for (final label in ['Accueil', 'Classes', 'Élèves', 'Suivi', 'Plus']) {
      expect(navDestination(label), findsOneWidget);
    }
    expect(find.text('Créer une classe'), findsOneWidget);

    await tapAndSettle(tester, navDestination('Classes'));
    expect(find.text('Aucune classe'), findsOneWidget);
    await tapAndSettle(tester, navDestination('Élèves'));
    expect(find.text('Créez d’abord une classe'), findsOneWidget);
    await tapAndSettle(tester, navDestination('Suivi'));
    expect(find.text('Appel du jour'), findsOneWidget);
    await tapAndSettle(tester, navDestination('Plus'));
    expect(find.text('À propos'), findsOneWidget);
  });

  testWidgets('créer une classe depuis le formulaire', (tester) async {
    final app = TestApp();
    final repository = app.classrooms;
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Classes'));
    await tapAndSettle(tester, find.text('Nouvelle classe'));

    // Un formulaire vide est refusé avec des explications.
    await tapAndSettle(tester, find.byKey(const Key('classroom-save')));
    expect(find.text('Saisissez le nom de la classe.'), findsOneWidget);
    expect(find.text('Choisissez le niveau scolaire.'), findsOneWidget);
    expect(repository.count, 0);

    await tester.enterText(find.byKey(const Key('classroom-name')), '7ème A');
    await tapAndSettle(tester, find.byKey(const Key('classroom-level')));
    await tester.tap(find.text('7ème année').last);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byKey(const Key('classroom-save')));

    expect(repository.count, 1);
    expect(find.text('7ème A'), findsOneWidget);
    expect(find.text('Classe créée.'), findsOneWidget);
  });

  testWidgets('la suppression demande une confirmation', (tester) async {
    final app = TestApp();
    final repository = app.classrooms;
    await repository.create(_draft('8ème C'));
    await pumpApp(tester, app);

    await tapAndSettle(tester, find.text('8ème C'));
    await tapAndSettle(tester, find.byTooltip('Supprimer'));
    await tapAndSettle(tester, find.text('Annuler'));
    expect(repository.count, 1);

    await tapAndSettle(tester, find.byTooltip('Supprimer'));
    await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(repository.count, 0);
    expect(find.text('Classe supprimée.'), findsOneWidget);
    expect(find.text('Créer une classe'), findsOneWidget);
  });

  testWidgets('modifier une classe', (tester) async {
    final app = TestApp();
    final repository = app.classrooms;
    await repository.create(_draft('9ème A'));
    await pumpApp(tester, app);

    await tapAndSettle(tester, find.text('9ème A'));
    await tapAndSettle(tester, find.byTooltip('Modifier'));
    await tester.enterText(find.byKey(const Key('classroom-name')), '9ème B');
    await tapAndSettle(tester, find.byKey(const Key('classroom-save')));

    expect((await repository.fetchAll()).single.name, '9ème B');
    expect(find.text('Classe modifiée.'), findsOneWidget);
  });

  testWidgets('le thème sombre et le nom sont pris en compte', (tester) async {
    await pumpApp(tester, TestApp());
    await tapAndSettle(tester, find.byTooltip('Paramètres'));

    await tapAndSettle(tester, find.text('Sombre'));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.enterText(
      find.byKey(const Key('settings-teacher')),
      'M. Diallo',
    );
    await tapAndSettle(tester, find.byKey(const Key('settings-save')));
    // L'infobulle est en français : on cherche le bouton par son type.
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.text('Bonjour, M. Diallo'), findsOneWidget);
  });
}
