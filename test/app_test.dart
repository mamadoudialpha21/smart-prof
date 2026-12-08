import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_prof/app.dart';
import 'package:smart_prof/core/utilities/school_year.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/providers/classroom_providers.dart';
import 'package:smart_prof/features/settings/providers/settings_providers.dart';
import 'package:smart_prof/features/settings/services/settings_repository.dart';

import 'support/in_memory_classroom_repository.dart';

Future<void> _pumpApp(
  WidgetTester tester,
  InMemoryClassroomRepository repository,
) async {
  // Écran de téléphone en hauteur (540 x 1200 points).
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        classroomRepositoryProvider.overrideWithValue(repository),
        settingsRepositoryProvider.overrideWithValue(
          SettingsRepository(preferences),
        ),
      ],
      child: const SmartProfApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

ClassroomDraft _draft(String name) => ClassroomDraft(
  name: name,
  level: '7ème année',
  schoolYear: schoolYearFor(DateTime.now()),
);

void main() {
  testWidgets('les cinq sections sont accessibles', (tester) async {
    await _pumpApp(tester, InMemoryClassroomRepository());

    for (final label in ['Accueil', 'Classes', 'Élèves', 'Suivi', 'Plus']) {
      expect(_destination(label), findsOneWidget);
    }
    expect(find.text('Créer une classe'), findsOneWidget);

    await _tap(tester, _destination('Classes'));
    expect(find.text('Aucune classe'), findsOneWidget);
    await _tap(tester, _destination('Élèves'));
    expect(find.text('Gestion des élèves'), findsOneWidget);
    await _tap(tester, _destination('Suivi'));
    expect(find.text('Présences et notes'), findsOneWidget);
    await _tap(tester, _destination('Plus'));
    expect(find.text('À propos'), findsOneWidget);
  });

  testWidgets('créer une classe depuis le formulaire', (tester) async {
    final repository = InMemoryClassroomRepository();
    await _pumpApp(tester, repository);
    await _tap(tester, _destination('Classes'));
    await _tap(tester, find.text('Nouvelle classe'));

    // Un formulaire vide est refusé avec des explications.
    await _tap(tester, find.byKey(const Key('classroom-save')));
    expect(find.text('Saisissez le nom de la classe.'), findsOneWidget);
    expect(find.text('Choisissez le niveau scolaire.'), findsOneWidget);
    expect(repository.count, 0);

    await tester.enterText(find.byKey(const Key('classroom-name')), '7ème A');
    await _tap(tester, find.byKey(const Key('classroom-level')));
    await tester.tap(find.text('7ème année').last);
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('classroom-save')));

    expect(repository.count, 1);
    expect(find.text('7ème A'), findsOneWidget);
    expect(find.text('Classe créée.'), findsOneWidget);
  });

  testWidgets('la suppression demande une confirmation', (tester) async {
    final repository = InMemoryClassroomRepository();
    await repository.create(_draft('8ème C'));
    await _pumpApp(tester, repository);

    await _tap(tester, find.text('8ème C'));
    await _tap(tester, find.byTooltip('Supprimer'));
    await _tap(tester, find.text('Annuler'));
    expect(repository.count, 1);

    await _tap(tester, find.byTooltip('Supprimer'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(repository.count, 0);
    expect(find.text('Classe supprimée.'), findsOneWidget);
    expect(find.text('Créer une classe'), findsOneWidget);
  });

  testWidgets('modifier une classe', (tester) async {
    final repository = InMemoryClassroomRepository();
    await repository.create(_draft('9ème A'));
    await _pumpApp(tester, repository);

    await _tap(tester, find.text('9ème A'));
    await _tap(tester, find.byTooltip('Modifier'));
    await tester.enterText(find.byKey(const Key('classroom-name')), '9ème B');
    await _tap(tester, find.byKey(const Key('classroom-save')));

    expect((await repository.fetchAll()).single.name, '9ème B');
    expect(find.text('Classe modifiée.'), findsOneWidget);
  });

  testWidgets('le thème sombre et le nom sont pris en compte', (tester) async {
    await _pumpApp(tester, InMemoryClassroomRepository());
    await _tap(tester, find.byTooltip('Paramètres'));

    await _tap(tester, find.text('Sombre'));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.enterText(
      find.byKey(const Key('settings-teacher')),
      'M. Diallo',
    );
    await _tap(tester, find.byKey(const Key('settings-save')));
    // L'infobulle est en français : on cherche le bouton par son type.
    await _tap(tester, find.byType(BackButton));
    expect(find.text('Bonjour, M. Diallo'), findsOneWidget);
  });
}
