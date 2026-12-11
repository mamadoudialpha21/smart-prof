import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/numbers.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../students/providers/student_providers.dart';
import '../../students/services/student_list.dart';
import '../models/evaluation.dart';
import '../models/grade.dart';
import '../models/subject.dart';
import '../providers/grade_providers.dart';
import '../widgets/classroom_scaffold.dart';

/// Évaluations d'une classe : devoirs, compositions, interrogations…
class EvaluationsScreen extends ConsumerWidget {
  const EvaluationsScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClassroomScaffold(
      title: 'Évaluations et notes',
      classroomId: classroomId,
      floatingActionButtonBuilder: (context, classroom) =>
          FloatingActionButton.extended(
            key: const Key('evaluation-add'),
            onPressed: () => context.push(Routes.newEvaluationIn(classroom.id)),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle évaluation'),
          ),
      bodyBuilder: (context, classroom) => _Body(classroom: classroom),
    );
  }
}

enum _Action { grades, edit, delete }

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.classroom});

  final Classroom classroom;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  int? _trimester;

  Future<void> _delete(Evaluation evaluation) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(gradesControllerProvider);
    final impact = await controller.evaluationImpact(evaluation.id);
    if (!mounted) return;
    final lost = impact.describe();
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer l’évaluation ?',
      message:
          '« ${evaluation.title} » sera supprimée définitivement'
          '${lost == null ? '.' : ', avec : $lost.'}\n\n'
          'Cette action est irréversible.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    await guarded(
      messenger,
      () => controller.deleteEvaluation(evaluation.id),
      success: 'Évaluation supprimée.',
      failure: 'La suppression a échoué. Réessayez.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final classroom = widget.classroom;
    final subjects = ref.watch(subjectsProvider);
    return subjects.view(
      onRetry: () => ref.invalidate(subjectsProvider),
      data: (all) {
        final mine = {
          for (final s in all)
            if (s.classroomId == classroom.id) s.id: s,
        };
        if (mine.isEmpty) {
          return Center(
            child: EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'Commencez par les matières',
              message:
                  'Une évaluation appartient à une matière. Ajoutez les '
                  'matières de cette classe pour pouvoir la créer.',
              action: FilledButton.icon(
                onPressed: () =>
                    context.push(Routes.subjectsFor(classroomId: classroom.id)),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Définir les matières'),
              ),
            ),
          );
        }
        return ref
            .watch(evaluationsProvider)
            .view(
              onRetry: () => ref.invalidate(evaluationsProvider),
              data: (evaluations) => _list(context, mine, evaluations),
            );
      },
    );
  }

  Widget _list(
    BuildContext context,
    Map<int, Subject> subjects,
    List<Evaluation> evaluations,
  ) {
    final classroom = widget.classroom;
    final roster = filterStudents(
      ref.watch(studentsProvider).value ?? const [],
      classroomId: classroom.id,
    ).length;
    final grades = ref.watch(classroomGradesProvider(classroom.id)).value;
    final entered = <int, int>{};
    for (final grade in grades ?? const <Grade>[]) {
      entered[grade.evaluationId] = (entered[grade.evaluationId] ?? 0) + 1;
    }

    final all = [
      for (final e in evaluations)
        if (subjects.containsKey(e.subjectId)) e,
    ];
    final shown =
        [
          for (final e in all)
            if (_trimester == null || e.trimester == _trimester) e,
        ]..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : b.id.compareTo(a.id);
        });

    return PageBody(
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              key: const Key('filter-all'),
              label: const Text('Toutes'),
              selected: _trimester == null,
              onSelected: (_) => setState(() => _trimester = null),
            ),
            for (final number in [1, 2, 3])
              ChoiceChip(
                key: Key('filter-t$number'),
                label: Text('Trimestre $number'),
                selected: _trimester == number,
                onSelected: (_) => setState(() => _trimester = number),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (all.isEmpty)
          const EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Aucune évaluation',
            message:
                'Créez une évaluation avec le bouton ci-dessous, puis '
                'saisissez les notes des élèves.',
          )
        else if (shown.isEmpty)
          const EmptyState(
            icon: Icons.filter_list_off,
            title: 'Aucune évaluation',
            message: 'Aucune évaluation pour ce trimestre.',
          )
        else
          for (final e in shown)
            Card(
              child: ListTile(
                key: Key('evaluation-${e.id}'),
                isThreeLine: true,
                title: Text(e.title),
                subtitle: Text(
                  '${subjects[e.subjectId]!.name} • ${e.kind.label}\n'
                  '${formatDate(e.date)} • T${e.trimester} • '
                  'sur ${formatScore(e.maxScore)} • '
                  'coef. ${formatScore(e.coefficient)}\n'
                  'Notes saisies : ${entered[e.id] ?? 0}/$roster',
                ),
                onTap: () => context.push(Routes.gradeEntry(e.id)),
                trailing: PopupMenuButton<_Action>(
                  key: Key('evaluation-menu-${e.id}'),
                  tooltip: 'Actions',
                  onSelected: (action) {
                    switch (action) {
                      case _Action.grades:
                        context.push(Routes.gradeEntry(e.id));
                      case _Action.edit:
                        context.push(Routes.editEvaluation(e.id));
                      case _Action.delete:
                        _delete(e);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _Action.grades,
                      child: Text('Saisir les notes'),
                    ),
                    PopupMenuItem(value: _Action.edit, child: Text('Modifier')),
                    PopupMenuItem(
                      value: _Action.delete,
                      child: Text('Supprimer'),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
