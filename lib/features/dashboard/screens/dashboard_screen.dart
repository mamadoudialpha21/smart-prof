import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../attendance/models/attendance.dart';
import '../../attendance/providers/attendance_providers.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../classrooms/services/classroom_list.dart';
import '../../classrooms/widgets/classroom_card.dart';
import '../../settings/providers/settings_providers.dart';
import '../../students/providers/student_providers.dart';
import '../services/dashboard_stats.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _previewCount = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final classrooms = ref.watch(classroomsProvider);
    final students = ref.watch(studentsProvider);
    final today = dateOnly(DateTime.now());
    final year = settings.schoolYear(today);
    final recent = ref.watch(
      attendanceProvider(
        AttendanceFilter(
          from: today.subtract(
            const Duration(days: DashboardStats.recentDays - 1),
          ),
          to: today,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppInfo.name),
        actions: [
          IconButton(
            tooltip: 'Paramètres',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (all) => students.view(
          onRetry: () => ref.invalidate(studentsProvider),
          data: (allStudents) => recent.view(
            onRetry: () => ref.invalidate(attendanceProvider),
            data: (records) {
              final current = filterClassrooms(all, schoolYear: year);
              final stats = DashboardStats.compute(
                classrooms: current,
                students: allStudents,
                recentRecords: records,
                today: today,
              );
              final names = {for (final s in allStudents) s.id: s};
              return PageBody(
                children: [
                  _Header(
                    teacherName: settings.teacherName,
                    schoolName: settings.schoolName,
                    schoolYear: year,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: StatCard(
                          icon: Icons.class_,
                          label: 'Classes',
                          value: '${stats.classes}',
                          color: AppColors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          icon: Icons.groups,
                          label:
                              'Élèves (${stats.counts.boys} G, ${stats.counts.girls} F)',
                          value: '${stats.students}',
                          color: AppColors.cyan,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: StatCard(
                          icon: Icons.check_circle_outline,
                          label: 'Présence aujourd’hui',
                          value: formatPercent(stats.today.rate),
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          icon: Icons.person_off_outlined,
                          label: 'Absents aujourd’hui',
                          value: stats.today.total == 0
                              ? '—'
                              : '${stats.today.absences}',
                          color: AppColors.red,
                        ),
                      ),
                    ],
                  ),
                  if (stats.notCalledToday.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Appels à faire aujourd’hui',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    for (final classroom in stats.notCalledToday)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.fact_check_outlined),
                          title: Text(classroom.name),
                          subtitle: const Text('Appel pas encore fait'),
                          trailing: FilledButton.tonal(
                            onPressed: () => context.push(
                              Routes.callFor(classroomId: classroom.id),
                            ),
                            child: const Text('Faire l’appel'),
                          ),
                        ),
                      ),
                  ],
                  if (stats.frequentAbsentees.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Alertes d’absences',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text(
                      '${DashboardStats.alertAbsences} absences ou plus '
                      'sur ${DashboardStats.recentDays} jours',
                    ),
                    const SizedBox(height: 8),
                    for (final item in stats.frequentAbsentees)
                      if (names[item.studentId] case final student?)
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.red,
                            ),
                            title: Text(student.fullName),
                            subtitle: Text(
                              '${item.summary.absences} absences '
                              '(${item.summary.absent} non justifiées)',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push(Routes.student(student.id)),
                          ),
                        ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'Mes classes',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (current.isEmpty)
                    Card(
                      child: EmptyState(
                        icon: Icons.add_home_work_outlined,
                        title: 'Aucune classe en $year',
                        message: 'Créez votre première classe pour commencer.',
                        action: FilledButton.icon(
                          onPressed: () => context.push(Routes.newClassroom),
                          icon: const Icon(Icons.add),
                          label: const Text('Créer une classe'),
                        ),
                      ),
                    )
                  else
                    for (final classroom in current.take(_previewCount))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ClassroomCard(classroom: classroom),
                      ),
                  if (current.length > _previewCount)
                    TextButton(
                      onPressed: () => context.go(Routes.classrooms),
                      child: Text('Voir les ${current.length} classes'),
                    ),
                  const SizedBox(height: 12),
                  const Card(
                    child: ListTile(
                      leading: Icon(Icons.insights_outlined),
                      title: Text('Bientôt sur l’accueil'),
                      subtitle: Text(
                        'Moyennes, classements et graphiques apparaîtront ici '
                        'avec les modules de notes et de statistiques.',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.teacherName,
    required this.schoolName,
    required this.schoolYear,
  });

  final String teacherName;
  final String schoolName;
  final String schoolYear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.blue],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            teacherName.isEmpty ? 'Bonjour' : 'Bonjour, $teacherName',
            style: text.headlineSmall?.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            schoolName.isEmpty
                ? 'Ajoutez votre établissement dans les paramètres'
                : schoolName,
            style: text.bodyMedium?.copyWith(color: AppColors.white),
          ),
          const SizedBox(height: 12),
          Text(
            'Année scolaire $schoolYear',
            style: text.labelLarge?.copyWith(color: AppColors.white),
          ),
        ],
      ),
    );
  }
}
