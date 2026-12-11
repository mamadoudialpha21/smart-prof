import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:smart_prof/core/utilities/school_year.dart';
import 'package:smart_prof/features/classrooms/widgets/classroom_card.dart';
import 'package:smart_prof/features/grades/models/evaluation.dart';

import '../../support/app_harness.dart';

Future<void> _openTracking(WidgetTester tester, String tile) async {
  await tapAndSettle(tester, navDestination('Suivi'));
  await tapAndSettle(tester, find.byKey(Key(tile)));
}

/// Bouton retour de la barre du haut. `tester.pageBack()` le cherche par son
/// infobulle anglaise « Back », absente dans une application en français.
Future<void> _back(WidgetTester tester) =>
    tapAndSettle(tester, find.byType(BackButton));

/// Une SnackBar reste affichée tant que le temps n'avance pas et recouvre le
/// bas de l'écran : on la laisse disparaître avant de toucher un bouton du bas.
Future<void> _clearMessages(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('matières : ajouter, refuser un doublon, modifier, supprimer', (
    tester,
  ) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-subjects');
    expect(find.text('Aucune matière'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('subject-add')));
    await tester.enterText(
      find.byKey(const Key('subject-name')),
      'Mathématiques',
    );
    await tester.enterText(find.byKey(const Key('subject-coefficient')), '4');
    await tapAndSettle(tester, find.byKey(const Key('subject-save')));

    expect(find.byKey(const Key('subject-name')), findsNothing);
    expect(find.text('Mathématiques'), findsOneWidget);
    expect(find.text('Coefficient 4 • aucune évaluation'), findsOneWidget);
    expect(_text(tester, 'subjects-total'), 'Total des coefficients : 4');
    expect(find.text('Matière ajoutée.'), findsOneWidget);
    final id = app.grades.subjectRows.keys.single;

    // Même nom, sans accents ni majuscules : refusé, la fenêtre reste ouverte.
    await tapAndSettle(tester, find.byKey(const Key('subject-add')));
    await tester.enterText(
      find.byKey(const Key('subject-name')),
      'MATHEMATIQUES',
    );
    await tapAndSettle(tester, find.byKey(const Key('subject-save')));
    expect(
      _text(tester, 'subject-error'),
      'Cette matière existe déjà dans cette classe.',
    );
    expect(app.grades.subjectRows.length, 1);

    // Coefficient invalide : refusé avant d'écrire.
    await tester.enterText(find.byKey(const Key('subject-name')), 'Français');
    await tester.enterText(find.byKey(const Key('subject-coefficient')), '0');
    await tapAndSettle(tester, find.byKey(const Key('subject-save')));
    expect(
      find.text('Le coefficient doit être supérieur à 0.'),
      findsOneWidget,
    );
    expect(app.grades.subjectRows.length, 1);
    await tapAndSettle(tester, find.text('Annuler'));

    // Modification.
    await tapAndSettle(tester, find.byKey(Key('subject-$id')));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('subject-name')))
          .controller!
          .text,
      'Mathématiques',
    );
    await tester.enterText(find.byKey(const Key('subject-coefficient')), '5,5');
    await tapAndSettle(tester, find.byKey(const Key('subject-save')));
    expect(find.text('Coefficient 5,5 • aucune évaluation'), findsOneWidget);
    expect(app.grades.subjectRows[id]!.coefficient, 5.5);

    // Suppression après confirmation.
    await tapAndSettle(tester, find.byKey(Key('subject-delete-$id')));
    expect(find.text('Supprimer la matière ?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Supprimer'));
    expect(app.grades.subjectRows, isEmpty);
    expect(find.text('Aucune matière'), findsOneWidget);
  });

  testWidgets('copier les matières d’une autre classe', (tester) async {
    final app = TestApp();
    final a = await app.addClassroom();
    final b = await app.addClassroom('7ème B');
    await app.grades.addSubject(a.id, 'Maths', coefficient: 4);
    await app.grades.addSubject(a.id, 'Français', coefficient: 3);
    await app.grades.addSubject(b.id, 'Maths', coefficient: 2);
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-subjects');

    await tapAndSettle(tester, find.byKey(const Key('grades-classroom')));
    await tapAndSettle(
      tester,
      find.text('7ème B (${schoolYearFor(DateTime.now())})').last,
    );
    expect(find.text('Coefficient 2 • aucune évaluation'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('subjects-menu')));
    await tapAndSettle(tester, find.text('Copier depuis une autre classe'));
    await tapAndSettle(
      tester,
      find.text('7ème A (${schoolYearFor(DateTime.now())})'),
    );

    final inB = app.grades.subjectRows.values.where(
      (s) => s.classroomId == b.id,
    );
    expect(inB.map((s) => s.name).toSet(), {'Maths', 'Français'});
    expect(
      inB.firstWhere((s) => s.name == 'Maths').coefficient,
      2,
      reason: 'une matière existante n’est jamais modifiée',
    );
    expect(find.text('1 matière ajoutée.'), findsOneWidget);
  });

  testWidgets('créer une évaluation puis saisir les notes', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await app.addStudent(classroom.id, 'Barry', 'Aly');
    await app.addStudent(classroom.id, 'Camara', 'Bintou');
    await app.addStudent(classroom.id, 'Diallo', 'Omar');
    await app.grades.addSubject(classroom.id, 'Mathématiques', coefficient: 4);
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-evaluations');
    expect(find.text('Aucune évaluation'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('evaluation-add')));
    // Sans titre : refusé.
    await tapAndSettle(tester, find.byKey(const Key('evaluation-save')));
    expect(find.text('Saisissez le titre de l’évaluation.'), findsOneWidget);
    expect(app.grades.evaluationRows, isEmpty);

    await tester.enterText(
      find.byKey(const Key('evaluation-title')),
      'Devoir 1',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('evaluation-max')))
          .controller!
          .text,
      '20',
      reason: 'le barème proposé suit la base des moyennes',
    );
    await tester.enterText(
      find.byKey(const Key('evaluation-coefficient')),
      '2',
    );
    await tapAndSettle(tester, find.byKey(const Key('evaluation-save')));

    final evaluation = app.grades.evaluationRows.values.single;
    expect(evaluation.title, 'Devoir 1');
    expect((evaluation.maxScore, evaluation.coefficient), (20.0, 2.0));
    expect(evaluation.trimester, inInclusiveRange(1, 3));
    // On arrive directement sur la saisie des notes.
    expect(find.text('Mathématiques • sur 20 • coef. 2'), findsOneWidget);
    expect(_text(tester, 'stat-count'), '0/3');

    await tester.enterText(find.byKey(const Key('grade-1')), '12,5');
    await tester.enterText(find.byKey(const Key('grade-2')), '25');
    await tester.pumpAndSettle();
    expect(find.text('Maximum 20.'), findsOneWidget);
    expect(_text(tester, 'stat-count'), '1/3');

    // Une note invalide bloque l'enregistrement : rien n'est écrit.
    await _clearMessages(tester);
    await tapAndSettle(tester, find.byKey(const Key('grades-save')));
    expect(
      find.text('Corrigez les notes signalées en rouge avant d’enregistrer.'),
      findsOneWidget,
    );
    expect(app.grades.gradeRows, isEmpty);

    await tester.enterText(find.byKey(const Key('grade-2')), '8');
    await tester.pumpAndSettle();
    expect(_text(tester, 'stat-count'), '2/3');
    expect(_text(tester, 'stat-average'), '10,25');
    expect(_text(tester, 'stat-highest'), '12,50');
    expect(_text(tester, 'stat-lowest'), '8,00');

    // Commentaire sur la note d'Aly.
    await tapAndSettle(tester, find.byKey(const Key('grade-comment-1')));
    await tester.enterText(
      find.byKey(const Key('comment-field')),
      'Très bon travail',
    );
    await tapAndSettle(tester, find.byKey(const Key('comment-save')));

    await _clearMessages(tester);
    await tapAndSettle(tester, find.byKey(const Key('grades-save')));
    expect(app.grades.scoresOf(evaluation.id), {1: 12.5, 2: 8.0});
    expect(
      app.grades.gradeRows.values.firstWhere((g) => g.studentId == 1).comment,
      'Très bon travail',
    );
    // Omar n'a pas de note : aucune ligne, surtout pas un zéro.
    expect(app.grades.gradeRows.values.where((g) => g.studentId == 3), isEmpty);

    // Retour à la liste, avec le compte des notes saisies.
    expect(find.text('Notes enregistrées.'), findsOneWidget);
    expect(find.textContaining('Notes saisies : 2/3'), findsOneWidget);

    // Réouverture : les notes sont relues, effacer une note la supprime.
    await tapAndSettle(tester, find.byKey(Key('evaluation-${evaluation.id}')));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('grade-1')))
          .controller!
          .text,
      '12,5',
    );
    await tester.enterText(find.byKey(const Key('grade-2')), '');
    await _clearMessages(tester);
    await tapAndSettle(tester, find.byKey(const Key('grades-save')));
    expect(app.grades.scoresOf(evaluation.id), {1: 12.5});
  });

  testWidgets('évaluations : filtrer, modifier, supprimer', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final barry = await app.addStudent(classroom.id, 'Barry', 'Aly');
    await app.addStudent(classroom.id, 'Camara', 'Bintou');
    final maths = await app.grades.addSubject(classroom.id, 'Mathématiques');
    final first = await app.grades.addEvaluation(maths.id, 'Devoir 1');
    final second = await app.grades.addEvaluation(
      maths.id,
      'Composition',
      trimester: 2,
      date: DateTime(2027, 2, 1),
    );
    await app.grades.addGrades(first.id, {barry.id: 17.5});
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-evaluations');

    expect(find.text('Devoir 1'), findsOneWidget);
    expect(find.text('Composition'), findsOneWidget);
    expect(find.textContaining('Notes saisies : 1/2'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('filter-t2')));
    expect(find.text('Devoir 1'), findsNothing);
    expect(find.text('Composition'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('filter-all')));
    expect(find.text('Devoir 1'), findsOneWidget);

    // Modifier : le barème ne peut pas passer sous la note de 17,5.
    await tapAndSettle(tester, find.byKey(Key('evaluation-menu-${first.id}')));
    await tapAndSettle(tester, find.text('Modifier'));
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('evaluation-title')))
          .controller!
          .text,
      'Devoir 1',
    );
    await tester.enterText(find.byKey(const Key('evaluation-max')), '10');
    await tapAndSettle(tester, find.byKey(const Key('evaluation-save')));
    expect(
      find.textContaining('Une note déjà saisie vaut 17,5'),
      findsOneWidget,
    );
    expect(app.grades.evaluationRows[first.id]!.maxScore, 20);

    await tester.enterText(find.byKey(const Key('evaluation-max')), '40');
    await tester.enterText(
      find.byKey(const Key('evaluation-title')),
      'Devoir 1 corrigé',
    );
    await tapAndSettle(tester, find.byKey(const Key('evaluation-save')));
    expect(app.grades.evaluationRows[first.id]!.maxScore, 40);
    expect(find.text('Devoir 1 corrigé'), findsOneWidget);
    expect(find.text('Évaluation modifiée.'), findsOneWidget);

    // Supprimer : la confirmation annonce les notes perdues.
    await tapAndSettle(tester, find.byKey(Key('evaluation-menu-${first.id}')));
    await tapAndSettle(tester, find.text('Supprimer'));
    expect(find.textContaining('avec : 1 note'), findsOneWidget);
    await tapAndSettle(tester, find.text('Supprimer'));
    expect(app.grades.evaluationRows.keys, [second.id]);
    expect(app.grades.gradeRows, isEmpty);
    expect(find.text('Devoir 1 corrigé'), findsNothing);
  });

  testWidgets('sans matière, l’évaluation renvoie vers les matières', (
    tester,
  ) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-evaluations');

    expect(find.text('Commencez par les matières'), findsOneWidget);
    await tapAndSettle(tester, find.text('Définir les matières'));
    expect(find.text('Matières et coefficients'), findsOneWidget);
  });

  testWidgets('résultats : moyennes pondérées, rangs, NC et partielle', (
    tester,
  ) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final barry = await app.addStudent(classroom.id, 'Barry', 'Aly');
    final camara = await app.addStudent(classroom.id, 'Camara', 'Bintou');
    final diallo = await app.addStudent(classroom.id, 'Diallo', 'Omar');
    await app.addStudent(classroom.id, 'Sow', 'Fatou');
    final maths = await app.grades.addSubject(
      classroom.id,
      'Maths',
      coefficient: 4,
    );
    final french = await app.grades.addSubject(
      classroom.id,
      'Français',
      coefficient: 2,
    );
    final m1 = await app.grades.addEvaluation(maths.id, 'Devoir maths');
    final f1 = await app.grades.addEvaluation(french.id, 'Devoir français');
    await app.grades.addGrades(m1.id, {
      barry.id: 16,
      camara.id: 10,
      diallo.id: 8,
    });
    await app.grades.addGrades(f1.id, {barry.id: 12, camara.id: 14});
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-results');
    // Le trimestre affiché au départ dépend de la date du jour : on le fixe.
    await tapAndSettle(tester, find.text('T1'));

    // Barry : (16×4 + 12×2) / 6 = 14,67 ; Camara : (10×4 + 14×2) / 6 = 11,33 ;
    // Omar : une seule matière (8), donc moyenne partielle ; Fatou : aucune note.
    expect(_text(tester, 'rank-${barry.id}'), '1er');
    expect(_text(tester, 'rank-${camara.id}'), '2e');
    expect(_text(tester, 'rank-${diallo.id}'), '3e');
    expect(_text(tester, 'rank-4'), 'NC');
    expect(find.text('Moyenne : 14,67 / 20 • Bien'), findsOneWidget);
    expect(find.text('Moyenne : 11,33 / 20 • Passable'), findsOneWidget);
    expect(
      find.textContaining('Moyenne partielle : 1 matière sur 2'),
      findsOneWidget,
    );
    expect(find.text('Aucune note pour cette période'), findsOneWidget);

    expect(_text(tester, 'class-average'), '11,33 / 20');
    expect(_text(tester, 'class-highest'), '14,67');
    expect(_text(tester, 'class-lowest'), '8,00');
    expect(_text(tester, 'class-pass-rate'), '66,7 %');
    expect(_text(tester, 'class-ranked'), '3 sur 4');
    expect(_text(tester, 'subject-average-${maths.id}'), '11,33');
    expect(_text(tester, 'subject-average-${french.id}'), '13,00');

    // Détail par matière d'un élève.
    await tapAndSettle(tester, find.byKey(Key('result-${barry.id}')));
    expect(find.text('Maths (coef. 4)'), findsOneWidget);
    expect(find.text('16,00 • 1er'), findsOneWidget);

    // Un autre trimestre sans note : aucune moyenne, jamais 0.
    await tapAndSettle(tester, find.text('T2'));
    expect(find.byKey(const Key('results-empty')), findsOneWidget);
    expect(_text(tester, 'rank-${barry.id}'), 'NC');
    expect(find.text('Moyenne : 0,00 / 20 • Faible'), findsNothing);

    // L'année reprend les trimestres qui ont des notes.
    await tapAndSettle(tester, find.text('Annuel'));
    expect(
      find.text('Moyenne : 14,67 / 20 • Bien\nSur 1 trimestre'),
      findsOneWidget,
    );
    expect(_text(tester, 'rank-${barry.id}'), '1er');
  });

  testWidgets('fiche élève : moyennes par trimestre et rang', (tester) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    final barry = await app.addStudent(classroom.id, 'Barry', 'Aly');
    final camara = await app.addStudent(classroom.id, 'Camara', 'Bintou');
    final maths = await app.grades.addSubject(
      classroom.id,
      'Maths',
      coefficient: 3,
    );
    final t1 = await app.grades.addEvaluation(maths.id, 'Devoir 1');
    await app.grades.addGrades(t1.id, {barry.id: 15, camara.id: 17});
    await pumpApp(tester, app);

    await tapAndSettle(tester, navDestination('Élèves'));
    await tapAndSettle(tester, find.text('BARRY Aly'));
    await tester.ensureVisible(find.byKey(const Key('student-results')));
    await tester.pumpAndSettle();

    expect(_text(tester, 'student-average-1'), '15,00');
    expect(_text(tester, 'student-average-2'), '—');
    expect(_text(tester, 'student-average-3'), '—');
    expect(_text(tester, 'student-average-annual'), '15,00');
    expect(find.text('2e sur 2'), findsWidgets);

    await tapAndSettle(tester, find.byKey(const Key('student-results')));
    expect(find.text('Résultats et classement'), findsOneWidget);
  });

  testWidgets('la fiche d’une classe mène aux notes', (tester) async {
    final app = TestApp();
    await app.addClassroom();
    await pumpApp(tester, app);
    await tapAndSettle(tester, navDestination('Classes'));
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(ClassroomCard),
        matching: find.text('7ème A'),
      ),
    );

    await tapAndSettle(tester, find.byKey(const Key('classroom-subjects')));
    expect(find.text('Matières et coefficients'), findsOneWidget);
    await _back(tester);

    await tapAndSettle(tester, find.byKey(const Key('classroom-evaluations')));
    expect(find.text('Évaluations et notes'), findsOneWidget);
    await _back(tester);

    await tapAndSettle(tester, find.byKey(const Key('classroom-results')));
    expect(find.text('Résultats et classement'), findsOneWidget);
  });

  testWidgets('plusieurs classes : choisir la classe sur la page', (
    tester,
  ) async {
    final app = TestApp();
    final a = await app.addClassroom();
    final b = await app.addClassroom('7ème B');
    final mathsA = await app.grades.addSubject(a.id, 'Maths');
    final mathsB = await app.grades.addSubject(b.id, 'Maths');
    await app.grades.addEvaluation(mathsA.id, 'Devoir A');
    await app.grades.addEvaluation(mathsB.id, 'Devoir B');
    await pumpApp(tester, app);
    await _openTracking(tester, 'tracking-evaluations');

    expect(find.text('Choisissez une classe'), findsOneWidget);
    expect(find.byKey(const Key('evaluation-add')), findsNothing);

    await tapAndSettle(tester, find.byKey(const Key('grades-classroom')));
    await tapAndSettle(
      tester,
      find.text('7ème B (${schoolYearFor(DateTime.now())})').last,
    );
    expect(find.text('Devoir B'), findsOneWidget);
    expect(find.text('Devoir A'), findsNothing);
    expect(find.byKey(const Key('evaluation-add')), findsOneWidget);
  });

  testWidgets('réglages : la base des moyennes change le barème proposé', (
    tester,
  ) async {
    final app = TestApp();
    final classroom = await app.addClassroom();
    await app.grades.addSubject(classroom.id, 'Maths');
    await pumpApp(tester, app);

    await tapAndSettle(tester, navDestination('Plus'));
    await tapAndSettle(tester, find.text('Paramètres'));
    await tester.ensureVisible(find.byKey(const Key('settings-average-base')));
    await tester.pumpAndSettle();

    // Une base invalide est refusée.
    await tester.enterText(find.byKey(const Key('settings-average-base')), '3');
    await tapAndSettle(tester, find.byKey(const Key('settings-save-base')));
    expect(find.text('La base doit être entre 5 et 100.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('settings-average-base')),
      '10',
    );
    await tapAndSettle(tester, find.byKey(const Key('settings-save-base')));
    expect(find.text('Base des moyennes enregistrée.'), findsOneWidget);

    await _back(tester);
    await _openTracking(tester, 'tracking-evaluations');
    await tapAndSettle(tester, find.byKey(const Key('evaluation-add')));
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('evaluation-max')))
          .controller!
          .text,
      '10',
    );
  });

  test('les types d’évaluation ont un libellé en français', () {
    expect(EvaluationKind.values.map((k) => k.label), [
      'Devoir',
      'Interrogation',
      'Composition',
      'Examen',
      'Travaux pratiques',
      'Oral',
      'Autre',
    ]);
  });
}
