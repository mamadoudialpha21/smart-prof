import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../students/providers/student_providers.dart';
import '../models/classroom.dart';

/// Résumé d'une classe ; un appui ouvre sa fiche.
class ClassroomCard extends ConsumerWidget {
  const ClassroomCard({required this.classroom, super.key});

  final Classroom classroom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final capacity = classroom.capacity;
    final students = ref
        .watch(studentsProvider)
        .value
        ?.where((s) => s.classroomId == classroom.id && !s.isArchived)
        .length;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: scheme.primary.withValues(alpha: 0.14),
          child: Icon(Icons.class_, color: scheme.primary),
        ),
        title: Text(classroom.name),
        subtitle: Text(
          [
            classroom.level,
            classroom.schoolYear,
            if (students != null) '$students élève${students > 1 ? 's' : ''}',
            if (capacity != null) 'Prévu : $capacity',
          ].join(' • '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(Routes.classroom(classroom.id)),
      ),
    );
  }
}
