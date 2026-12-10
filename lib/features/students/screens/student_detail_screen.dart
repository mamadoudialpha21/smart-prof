import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/student_avatar.dart';
import '../../attendance/models/attendance.dart';
import '../../attendance/providers/attendance_providers.dart';
import '../../attendance/services/attendance_stats.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/student.dart';
import '../providers/student_providers.dart';

/// Fiche individuelle d'un élève.
class StudentDetailScreen extends ConsumerWidget {
  const StudentDetailScreen({required this.studentId, super.key});

  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(studentProvider(studentId))
        .when(
          skipLoadingOnReload: true,
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: EmptyState(
                icon: Icons.error_outline,
                title: 'Lecture impossible',
                message: 'La fiche n’a pas pu être lue.',
              ),
            ),
          ),
          data: (student) {
            if (student == null) {
              return Scaffold(
                appBar: AppBar(),
                body: const Center(
                  child: EmptyState(
                    icon: Icons.help_outline,
                    title: 'Élève introuvable',
                    message: 'Cet élève n’existe plus.',
                  ),
                ),
              );
            }
            return _Detail(student: student);
          },
        );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.student});

  final Student student;

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(studentControllerProvider);
    final archive = !student.isArchived;
    if (archive) {
      final confirmed = await confirmAction(
        context,
        title: 'Archiver l’élève ?',
        message:
            '${student.fullName} n’apparaîtra plus dans les appels ni dans '
            'les listes d’élèves actifs. Ses présences et ses notes sont '
            'conservées ; vous pourrez le restaurer à tout moment.',
        confirmLabel: 'Archiver',
      );
      if (!confirmed) return;
    }
    await guarded(
      messenger,
      () => controller.setArchived(student, archived: archive),
      success: archive ? 'Élève archivé.' : 'Élève restauré.',
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(studentControllerProvider);
    final impact = await ref.read(studentRepositoryProvider).impact(student.id);
    if (!context.mounted) return;
    final lost = impact.describe();
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer l’élève ?',
      message:
          '${student.fullName} sera supprimé définitivement'
          '${lost == null ? '.' : ', avec ses données : $lost.'}\n\n'
          'Cette action est irréversible. Pour garder son historique, '
          'archivez-le plutôt.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    final ok = await guarded(
      messenger,
      () => controller.delete(student),
      success: 'Élève supprimé.',
    );
    if (ok) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(Routes.students);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final classroom = ref
        .watch(classroomsProvider)
        .value
        ?.where((c) => c.id == student.classroomId)
        .firstOrNull;
    final birth = student.birthDate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche élève'),
        actions: [
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.editStudent(student.id)),
          ),
          PopupMenuButton<String>(
            tooltip: 'Plus d’actions',
            onSelected: (value) => value == 'archive'
                ? _archive(context, ref)
                : _delete(context, ref),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'archive',
                child: Text(student.isArchived ? 'Restaurer' : 'Archiver'),
              ),
              const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
            ],
          ),
        ],
      ),
      body: PageBody(
        children: [
          Center(child: StudentAvatar(student: student, radius: 52)),
          const SizedBox(height: 12),
          Text(
            student.fullName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Matricule ${student.matricule}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (student.isArchived)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text('Archivé le ${formatDate(student.archivedAt!)}'),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _info(
                  Icons.class_outlined,
                  'Classe',
                  classroom == null
                      ? 'Classe introuvable'
                      : '${classroom.name} (${classroom.schoolYear})',
                ),
                _info(Icons.wc, 'Sexe', student.sex.label),
                _info(
                  Icons.cake_outlined,
                  'Naissance',
                  birth == null
                      ? 'Non renseignée'
                      : '${formatLongDate(birth)} '
                            '(${ageOn(birth, DateTime.now())} ans)',
                ),
                _info(
                  Icons.family_restroom,
                  'Parent ou tuteur',
                  student.parentName ?? 'Non renseigné',
                ),
                _info(
                  Icons.phone_outlined,
                  'Téléphone du parent',
                  student.parentPhone ?? 'Non renseigné',
                ),
                _info(
                  Icons.home_outlined,
                  'Adresse',
                  student.address ?? 'Non renseignée',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _AttendanceCard(student: student),
          const SizedBox(height: 12),
          _HistoryCard(studentId: student.id),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    subtitle: SelectableText(value),
  );
}

class _AttendanceCard extends ConsumerWidget {
  const _AttendanceCard({required this.student});

  final Student student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(
      attendanceProvider(AttendanceFilter(studentId: student.id)),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: records.view(
          onRetry: () => ref.invalidate(attendanceProvider),
          data: (list) {
            final summary = AttendanceSummary.of(list);
            final theme = Theme.of(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Présences', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (summary.total == 0)
                  const Text('Aucun appel enregistré pour cet élève.')
                else ...[
                  Text(
                    'Taux de présence : ${formatPercent(summary.rate)}',
                    key: const Key('student-attendance-rate'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${summary.present} présent${summary.present > 1 ? 's' : ''}'
                    ' • ${summary.late} retard${summary.late > 1 ? 's' : ''}'
                    ' • ${summary.absent} absence${summary.absent > 1 ? 's' : ''}'
                    ' • ${summary.excused} justifiée${summary.excused > 1 ? 's' : ''}',
                  ),
                ],
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () =>
                      context.push(Routes.historyFor(studentId: student.id)),
                  icon: const Icon(Icons.history),
                  label: const Text('Voir l’historique'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.studentId});

  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(studentHistoryProvider(studentId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Parcours scolaire',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            history.view(
              onRetry: () => ref.invalidate(studentHistoryProvider),
              data: (entries) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in entries.reversed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${formatDate(entry.movedAt)} : '
                        '${entry.fromLabel == null ? 'inscrit en ' : 'passe de ${entry.fromLabel} à '}'
                        '${entry.toLabel}',
                      ),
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
