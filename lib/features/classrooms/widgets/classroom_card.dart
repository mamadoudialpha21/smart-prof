import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../models/classroom.dart';

/// Résumé d'une classe ; un appui ouvre sa fiche.
class ClassroomCard extends StatelessWidget {
  const ClassroomCard({required this.classroom, super.key});

  final Classroom classroom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final capacity = classroom.capacity;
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
            if (capacity != null) 'Effectif prévu : $capacity',
          ].join(' • '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(Routes.classroom(classroom.id)),
      ),
    );
  }
}
