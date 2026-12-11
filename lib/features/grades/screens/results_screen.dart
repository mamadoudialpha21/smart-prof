import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/numbers.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../settings/providers/settings_providers.dart';
import '../providers/grade_providers.dart';
import '../services/grade_calculator.dart';
import '../widgets/classroom_scaffold.dart';

/// Moyennes, classement et statistiques d'une classe par trimestre ou sur
/// l'année.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({this.classroomId, this.trimester, super.key});

  final int? classroomId;

  /// Trimestre affiché au départ ; sans valeur, le trimestre en cours.
  final int? trimester;

  @override
  Widget build(BuildContext context) {
    return ClassroomScaffold(
      title: 'Résultats et classement',
      classroomId: classroomId,
      bodyBuilder: (context, classroom) => _Body(
        key: ValueKey(classroom.id),
        classroom: classroom,
        initialTrimester: trimester,
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.classroom, this.initialTrimester, super.key});

  final Classroom classroom;
  final int? initialTrimester;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// 1 à 3 : trimestre ; 0 : année entière.
  int? _period;

  @override
  Widget build(BuildContext context) {
    final classroom = widget.classroom;
    final period = _period ??= switch (widget.initialTrimester) {
      final t? when t >= 1 && t <= 3 => t,
      _ =>
        ref
                .read(settingsProvider)
                .periods(classroom.schoolYear)
                .trimesterOf(DateTime.now()) ??
            0,
    };
    final query = ResultsQuery(
      classroom.id,
      period == 0 ? const GradePeriod.annual() : GradePeriod.trimester(period),
    );
    return ref
        .watch(periodResultsProvider(query))
        .view(
          onRetry: () {
            ref
              ..invalidate(subjectsProvider)
              ..invalidate(evaluationsProvider)
              ..invalidate(classroomGradesProvider(classroom.id));
          },
          data: (results) => PageBody(
            children: [
              SegmentedButton<int>(
                key: const Key('results-period'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('T1')),
                  ButtonSegment(value: 2, label: Text('T2')),
                  ButtonSegment(value: 3, label: Text('T3')),
                  ButtonSegment(value: 0, label: Text('Annuel')),
                ],
                selected: {period},
                onSelectionChanged: (selection) =>
                    setState(() => _period = selection.single),
              ),
              const SizedBox(height: 12),
              if (results.subjectStats.isEmpty)
                EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'Aucune matière',
                  message:
                      'Ajoutez les matières et saisissez des notes pour '
                      'obtenir les moyennes.',
                  action: FilledButton.icon(
                    onPressed: () => context.push(
                      Routes.subjectsFor(classroomId: classroom.id),
                    ),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Définir les matières'),
                  ),
                )
              else ...[
                _ClassCard(results: results),
                const SizedBox(height: 8),
                _Ranking(results: results),
                const SizedBox(height: 8),
                _SubjectsCard(results: results),
              ],
            ],
          ),
        );
  }
}

String _outOf(PeriodResults results) => '/ ${formatScore(results.base)}';

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.results});

  final PeriodResults results;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = results.stats;
    Widget line(String label, String value, {Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            key: key,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Classe — ${results.period.label}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (stats.withAverage == 0)
              const Text(
                'Aucune moyenne à calculer : aucune note saisie pour cette '
                'période.',
                key: Key('results-empty'),
              )
            else ...[
              line(
                'Moyenne de la classe',
                '${formatAverage(stats.average)} ${_outOf(results)}',
                key: const Key('class-average'),
              ),
              line(
                'Plus forte moyenne',
                formatAverage(stats.highest),
                key: const Key('class-highest'),
              ),
              line(
                'Plus faible moyenne',
                formatAverage(stats.lowest),
                key: const Key('class-lowest'),
              ),
              line(
                'Taux de réussite (≥ ${formatScore(stats.passMark)})',
                formatPercent(stats.passRate),
                key: const Key('class-pass-rate'),
              ),
            ],
            line(
              'Élèves classés',
              '${stats.withAverage} sur ${stats.total}',
              key: const Key('class-ranked'),
            ),
            if (results.period.isAnnual) ...[
              const SizedBox(height: 6),
              Text(
                'La moyenne annuelle est la moyenne des trimestres qui '
                'ont des notes.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking({required this.results});

  final PeriodResults results;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text('Classement', style: theme.textTheme.titleMedium),
        ),
        if (results.results.isEmpty)
          const Padding(
            padding: EdgeInsets.all(4),
            child: Text('Aucun élève dans cette classe.'),
          ),
        for (final result in results.results)
          Card(
            child: ExpansionTile(
              key: Key('result-${result.student.id}'),
              leading: CircleAvatar(
                child: Text(
                  formatRank(result.rank),
                  key: Key('rank-${result.student.id}'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              title: Text(
                result.student.isArchived
                    ? '${result.student.fullName} (archivé)'
                    : result.student.fullName,
              ),
              subtitle: Text(_summary(result)),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final subject in result.subjects)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${subject.subject.name} '
                            '(coef. ${formatScore(subject.subject.coefficient)})',
                          ),
                        ),
                        Text(
                          subject.average == null
                              ? 'Aucune note'
                              : '${formatAverage(subject.average)} • '
                                    '${formatRank(subject.rank)}',
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        context.push(Routes.student(result.student.id)),
                    child: const Text('Voir la fiche de l’élève'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _summary(StudentResult result) {
    final general = result.general;
    if (general == null) return 'Aucune note pour cette période';
    final appreciation = appreciationFor(general, results.base);
    final lines = [
      'Moyenne : ${formatAverage(general)} ${_outOf(results)} • $appreciation',
      if (results.period.isAnnual)
        'Sur ${result.periodsCounted} trimestre'
            '${result.periodsCounted > 1 ? 's' : ''}',
      if (result.isPartial)
        'Moyenne partielle : ${result.subjectsCounted} matière'
            '${result.subjectsCounted > 1 ? 's' : ''} sur '
            '${result.subjects.length}',
    ];
    return lines.join('\n');
  }
}

class _SubjectsCard extends StatelessWidget {
  const _SubjectsCard({required this.results});

  final PeriodResults results;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Moyennes par matière', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final stats in results.subjectStats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(stats.subject.name),
                          Text(
                            stats.count == 0
                                ? 'Aucune note'
                                : 'Max ${formatAverage(stats.highest)} • '
                                      'Min ${formatAverage(stats.lowest)} • '
                                      '${stats.count} élève'
                                      '${stats.count > 1 ? 's' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatAverage(stats.average),
                      key: Key('subject-average-${stats.subject.id}'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
