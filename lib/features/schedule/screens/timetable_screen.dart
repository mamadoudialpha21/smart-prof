import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/lesson.dart';
import '../providers/schedule_providers.dart';
import '../services/agenda.dart';

/// Emploi du temps de la semaine : les cours de chaque jour, pour une classe
/// ou pour toutes.
class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

enum _Action { edit, delete }

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  int? _classroomId;

  @override
  void initState() {
    super.initState();
    _classroomId = widget.classroomId;
  }

  Future<void> _delete(Lesson lesson, String className) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(scheduleControllerProvider);
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer le cours ?',
      message:
          '« ${lesson.title} » (classe $className, '
          '${weekdayNamesFr[lesson.weekday - 1]} '
          '${formatTimeRange(lesson.startMinutes, lesson.endMinutes)}) '
          'sera retiré de l’emploi du temps.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    await guarded(
      messenger,
      () => controller.deleteLesson(lesson.id),
      success: 'Cours supprimé.',
      failure: 'La suppression a échoué. Réessayez.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emploi du temps'),
        actions: [
          IconButton(
            key: const Key('timetable-calendar'),
            tooltip: 'Calendrier',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push(Routes.calendar),
          ),
        ],
      ),
      floatingActionButton: (classrooms.value ?? const []).isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('lesson-add'),
              onPressed: () =>
                  context.push(Routes.newLessonOn(classroomId: _classroomId)),
              icon: const Icon(Icons.add),
              label: const Text('Nouveau cours'),
            ),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (all) {
          if (all.isEmpty) {
            return Center(
              child: EmptyState(
                icon: Icons.class_outlined,
                title: 'Aucune classe',
                message:
                    'Créez une classe pour construire votre emploi du temps.',
                action: FilledButton.icon(
                  onPressed: () => context.push(Routes.newClassroom),
                  icon: const Icon(Icons.add),
                  label: const Text('Créer une classe'),
                ),
              ),
            );
          }
          return ref
              .watch(lessonsProvider)
              .view(
                onRetry: () => ref.invalidate(lessonsProvider),
                data: (lessons) => _week(context, all, lessons),
              );
        },
      ),
    );
  }

  Widget _week(
    BuildContext context,
    List<Classroom> classrooms,
    List<Lesson> lessons,
  ) {
    final names = {for (final c in classrooms) c.id: c.name};
    // Une classe supprimée (lien ancien) : on revient à « Toutes ».
    final selected = names.containsKey(_classroomId) ? _classroomId : null;
    final shown = [
      for (final l in lessons)
        if (selected == null || l.classroomId == selected) l,
    ];
    final byDay = lessonsByWeekday(shown);
    final totalMinutes = shown.fold<int>(
      0,
      (sum, l) => sum + l.durationMinutes,
    );
    final today = DateTime.now().weekday;
    final days = [1, 2, 3, 4, 5, 6, if (byDay.containsKey(7)) 7];
    final theme = Theme.of(context);

    return PageBody(
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              key: const Key('timetable-all'),
              label: const Text('Toutes les classes'),
              selected: selected == null,
              onSelected: (_) => setState(() => _classroomId = null),
            ),
            for (final c in classrooms)
              ChoiceChip(
                key: Key('timetable-class-${c.id}'),
                label: Text(c.name),
                selected: selected == c.id,
                onSelected: (_) => setState(() => _classroomId = c.id),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          shown.isEmpty
              ? 'Aucun cours dans l’emploi du temps.'
              : '${shown.length} cours par semaine, '
                    '${formatDuration(totalMinutes)} au total.',
          key: const Key('timetable-summary'),
          style: theme.textTheme.bodyMedium,
        ),
        for (final day in days) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  capitalizeFirst(weekdayNamesFr[day - 1]) +
                      (day == today ? ' (aujourd’hui)' : ''),
                  key: Key('day-title-$day'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                key: Key('add-lesson-$day'),
                tooltip: 'Ajouter un cours le ${weekdayNamesFr[day - 1]}',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => context.push(
                  Routes.newLessonOn(classroomId: selected, weekday: day),
                ),
              ),
            ],
          ),
          if (!byDay.containsKey(day))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Aucun cours',
                key: Key('day-empty-$day'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            )
          else
            for (final lesson in byDay[day]!)
              Card(
                child: ListTile(
                  key: Key('lesson-${lesson.id}'),
                  leading: Text(
                    formatMinutes(lesson.startMinutes),
                    style: theme.textTheme.titleMedium,
                  ),
                  title: Text(lesson.title),
                  subtitle: Text(
                    [
                      formatTimeRange(lesson.startMinutes, lesson.endMinutes),
                      'Classe ${names[lesson.classroomId] ?? 'supprimée'}',
                      if (lesson.room != null) 'salle ${lesson.room}',
                    ].join(' • '),
                  ),
                  onTap: () => context.push(Routes.editLesson(lesson.id)),
                  trailing: PopupMenuButton<_Action>(
                    key: Key('lesson-menu-${lesson.id}'),
                    tooltip: 'Actions',
                    onSelected: (action) {
                      switch (action) {
                        case _Action.edit:
                          context.push(Routes.editLesson(lesson.id));
                        case _Action.delete:
                          _delete(lesson, names[lesson.classroomId] ?? '');
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _Action.edit,
                        child: Text('Modifier'),
                      ),
                      PopupMenuItem(
                        value: _Action.delete,
                        child: Text('Supprimer'),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ],
    );
  }
}
