import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../students/providers/student_providers.dart';
import '../models/attendance.dart';
import '../providers/attendance_providers.dart';
import '../services/attendance_stats.dart';

/// Page « Suivi » : appel du jour, historique et rapports.
class TrackingScreen extends ConsumerWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classrooms = ref.watch(classroomsProvider);
    final students = ref.watch(studentsProvider);
    final today = dateOnly(DateTime.now());
    final year = ref.watch(settingsProvider).schoolYear(today);
    final todayRecords = ref.watch(
      attendanceProvider(AttendanceFilter(from: today, to: today)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Suivi')),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (all) => students.view(
          onRetry: () => ref.invalidate(studentsProvider),
          data: (allStudents) {
            final current = all.where((c) => c.schoolYear == year).toList();
            final withStudents = {
              for (final s in allStudents)
                if (!s.isArchived) s.classroomId,
            };
            final records = todayRecords.value ?? const <AttendanceRecord>[];
            return PageBody(
              children: [
                Text(
                  'Appel du jour',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(formatLongDate(today)),
                const SizedBox(height: 8),
                if (current.isEmpty)
                  Card(
                    child: EmptyState(
                      icon: Icons.add_home_work_outlined,
                      title: 'Aucune classe en $year',
                      message: 'Créez une classe pour faire l’appel.',
                      action: FilledButton.icon(
                        onPressed: () => context.push(Routes.newClassroom),
                        icon: const Icon(Icons.add),
                        label: const Text('Créer une classe'),
                      ),
                    ),
                  )
                else
                  for (final classroom in current)
                    _ClassRow(
                      classroom: classroom,
                      hasStudents: withStudents.contains(classroom.id),
                      records: [
                        for (final r in records)
                          if (r.classroomId == classroom.id) r,
                      ],
                    ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.fact_check_outlined),
                        title: const Text('Faire un appel'),
                        subtitle: const Text(
                          'Autre classe, autre date ou autre séance',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.call),
                      ),
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: const Text('Historique des présences'),
                        subtitle: const Text('Filtrer par classe et période'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.attendanceHistory),
                      ),
                      ListTile(
                        leading: const Icon(Icons.bar_chart),
                        title: const Text('Rapports de présences'),
                        subtitle: const Text(
                          'Mensuel, trimestriel, annuel et élèves souvent '
                          'absents',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.attendanceReport),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Notes', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('tracking-evaluations'),
                        leading: const Icon(Icons.edit_note),
                        title: const Text('Évaluations et notes'),
                        subtitle: const Text(
                          'Créer une évaluation et saisir les notes',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.evaluations),
                      ),
                      ListTile(
                        key: const Key('tracking-results'),
                        leading: const Icon(Icons.emoji_events_outlined),
                        title: const Text('Résultats et classement'),
                        subtitle: const Text(
                          'Moyennes par trimestre et sur l’année',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.results),
                      ),
                      ListTile(
                        key: const Key('tracking-subjects'),
                        leading: const Icon(Icons.menu_book_outlined),
                        title: const Text('Matières et coefficients'),
                        subtitle: const Text('Réglés classe par classe'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.subjects),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Emploi du temps',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('tracking-timetable'),
                        leading: const Icon(Icons.schedule),
                        title: const Text('Emploi du temps'),
                        subtitle: const Text(
                          'Les cours de la semaine, sans chevauchement',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.timetable),
                      ),
                      ListTile(
                        key: const Key('tracking-calendar'),
                        leading: const Icon(Icons.calendar_month_outlined),
                        title: const Text('Calendrier et événements'),
                        subtitle: const Text(
                          'Réunions, examens, congés et sorties',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.calendar),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.classroom,
    required this.hasStudents,
    required this.records,
  });

  final Classroom classroom;
  final bool hasStudents;
  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    final summary = AttendanceSummary.ofStatuses(
      dayStatusByStudent(records).values,
    );
    final String subtitle;
    if (!hasStudents) {
      subtitle = 'Aucun élève : ajoutez des élèves pour faire l’appel';
    } else if (records.isEmpty) {
      subtitle = 'Appel pas encore fait aujourd’hui';
    } else {
      subtitle =
          'Appel fait : ${summary.absences} absent'
          '${summary.absences > 1 ? 's' : ''}, ${summary.late} en retard';
    }
    final done = records.isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.check_circle : Icons.radio_button_unchecked,
          color: done ? scheme.primary : scheme.outline,
        ),
        title: Text(classroom.name),
        subtitle: Text(subtitle),
        trailing: hasStudents
            ? FilledButton.tonal(
                onPressed: () =>
                    context.push(Routes.callFor(classroomId: classroom.id)),
                child: Text(done ? 'Modifier' : 'Faire l’appel'),
              )
            : null,
      ),
    );
  }
}
