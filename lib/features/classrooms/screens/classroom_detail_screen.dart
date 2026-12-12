import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_body.dart';
import '../../attendance/models/attendance.dart';
import '../../attendance/providers/attendance_providers.dart';
import '../../attendance/services/attendance_stats.dart';
import '../../students/providers/student_providers.dart';
import '../../students/services/student_list.dart';
import '../models/classroom.dart';
import '../providers/classroom_providers.dart';

/// Fiche détaillée d'une classe.
class ClassroomDetailScreen extends ConsumerWidget {
  const ClassroomDetailScreen({required this.classroomId, super.key});

  final int classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classrooms = ref.watch(classroomsProvider);
    return classrooms.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(onRetry: () => ref.invalidate(classroomsProvider)),
      ),
      data: (all) {
        for (final classroom in all) {
          if (classroom.id == classroomId) {
            return _detail(context, ref, classroom);
          }
        }
        return Scaffold(
          appBar: AppBar(),
          body: const Center(
            child: EmptyState(
              icon: Icons.help_outline,
              title: 'Classe introuvable',
              message: 'Cette classe n’existe plus.',
            ),
          ),
        );
      },
    );
  }

  Widget _detail(BuildContext context, WidgetRef ref, Classroom classroom) {
    final capacity = classroom.capacity;
    final description = classroom.description;
    return Scaffold(
      appBar: AppBar(
        title: Text(classroom.name),
        actions: [
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.editClassroom(classroom.id)),
          ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref, classroom),
          ),
        ],
      ),
      body: PageBody(
        children: [
          Card(
            child: Column(
              children: [
                _info(Icons.stairs_outlined, 'Niveau', classroom.level),
                _info(
                  Icons.event_outlined,
                  'Année scolaire',
                  classroom.schoolYear,
                ),
                _info(
                  Icons.groups_outlined,
                  'Effectif prévu',
                  capacity == null ? 'Non renseigné' : '$capacity élèves',
                ),
                if (description != null)
                  _info(Icons.notes_outlined, 'Description', description),
                _info(
                  Icons.history,
                  'Dernière modification',
                  formatDate(classroom.updatedAt),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _StudentsCard(classroom: classroom),
          const SizedBox(height: 12),
          _AttendanceCard(classroom: classroom),
          const SizedBox(height: 12),
          _GradesCard(classroom: classroom),
          const SizedBox(height: 12),
          _ScheduleCard(classroom: classroom),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) =>
      ListTile(leading: Icon(icon), title: Text(label), subtitle: Text(value));

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Classroom classroom,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final notifier = ref.read(classroomsProvider.notifier);
    final impact = await ref
        .read(classroomRepositoryProvider)
        .impact(classroom.id);
    if (!context.mounted) return;
    final lost = impact.describe();

    final confirmed = await confirmAction(
      context,
      title: 'Supprimer la classe ?',
      message:
          'La classe « ${classroom.name} » (${classroom.schoolYear}) sera '
          'supprimée définitivement'
          '${lost == null ? '.' : ', avec : $lost.'}\n\n'
          'Cette action est irréversible.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;

    final ok = await guarded(
      messenger,
      () => notifier.remove(classroom.id),
      success: 'Classe supprimée.',
      failure: 'La suppression a échoué. Réessayez.',
    );
    if (!ok) return;
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.classrooms);
    }
  }
}

class _StudentsCard extends ConsumerWidget {
  const _StudentsCard({required this.classroom});

  final Classroom classroom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final students = ref.watch(studentsProvider).value;
    final active = students == null
        ? null
        : filterStudents(students, classroomId: classroom.id);
    final counts = active == null ? null : StudentCounts.of(active);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Élèves', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              counts == null
                  ? 'Chargement…'
                  : '${counts.total} élève${counts.total > 1 ? 's' : ''} • '
                        '${counts.boys} garçon${counts.boys > 1 ? 's' : ''} • '
                        '${counts.girls} fille${counts.girls > 1 ? 's' : ''}',
              key: const Key('classroom-student-counts'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () =>
                      context.push(Routes.classStudents(classroom.id)),
                  icon: const Icon(Icons.groups_outlined),
                  label: const Text('Voir les élèves'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      context.push(Routes.newStudentIn(classroom.id)),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Ajouter un élève'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceCard extends ConsumerWidget {
  const _AttendanceCard({required this.classroom});

  final Classroom classroom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref
        .watch(attendanceProvider(AttendanceFilter(classroomId: classroom.id)))
        .value;
    final summary = records == null ? null : AttendanceSummary.of(records);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Présences', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              summary == null || summary.total == 0
                  ? 'Aucun appel enregistré.'
                  : 'Taux de présence : ${formatPercent(summary.rate)}',
              key: const Key('classroom-attendance-rate'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () =>
                      context.push(Routes.callFor(classroomId: classroom.id)),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Faire l’appel'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(Routes.reportFor(classroomId: classroom.id)),
                  icon: const Icon(Icons.bar_chart),
                  label: const Text('Rapport'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push(
                    Routes.historyFor(classroomId: classroom.id),
                  ),
                  icon: const Icon(Icons.history),
                  label: const Text('Historique'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GradesCard extends StatelessWidget {
  const _GradesCard({required this.classroom});

  final Classroom classroom;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Notes', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('classroom-evaluations'),
                  onPressed: () => context.push(
                    Routes.evaluationsFor(classroomId: classroom.id),
                  ),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Évaluations et notes'),
                ),
                OutlinedButton.icon(
                  key: const Key('classroom-subjects'),
                  onPressed: () => context.push(
                    Routes.subjectsFor(classroomId: classroom.id),
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Matières'),
                ),
                OutlinedButton.icon(
                  key: const Key('classroom-results'),
                  onPressed: () => context.push(
                    Routes.resultsFor(classroomId: classroom.id),
                  ),
                  icon: const Icon(Icons.emoji_events_outlined),
                  label: const Text('Résultats'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.classroom});

  final Classroom classroom;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Emploi du temps',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('classroom-timetable'),
                  onPressed: () => context.push(
                    Routes.timetableFor(classroomId: classroom.id),
                  ),
                  icon: const Icon(Icons.schedule),
                  label: const Text('Cours de la semaine'),
                ),
                OutlinedButton.icon(
                  key: const Key('classroom-calendar'),
                  onPressed: () => context.push(Routes.calendar),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Calendrier'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
