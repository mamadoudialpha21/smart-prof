import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../classrooms/services/classroom_list.dart';
import '../../classrooms/widgets/classroom_card.dart';
import '../../settings/providers/settings_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _previewCount = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final classrooms = ref.watch(classroomsProvider);
    final year = settings.schoolYear(DateTime.now());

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
      body: classrooms.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            ErrorView(onRetry: () => ref.invalidate(classroomsProvider)),
        data: (all) {
          final current = filterClassrooms(all, schoolYear: year);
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
                      value: '${current.length}',
                      color: AppColors.blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      icon: Icons.groups,
                      label: 'Effectif prévu',
                      value: '${totalCapacity(current) ?? '—'}',
                      color: AppColors.cyan,
                    ),
                  ),
                ],
              ),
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
                    'Élèves, présences, moyennes et graphiques apparaîtront '
                    'ici quand ces modules seront développés.',
                  ),
                ),
              ),
            ],
          );
        },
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
