import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../shared/widgets/student_avatar.dart';
import '../models/student.dart';

/// Ligne de liste d'un élève ; un appui ouvre sa fiche.
class StudentTile extends StatelessWidget {
  const StudentTile({required this.student, this.classroomName, super.key});

  final Student student;
  final String? classroomName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: StudentAvatar(student: student),
        title: Text(student.fullName),
        subtitle: Text([student.matricule, ?classroomName].join(' • ')),
        trailing: student.isArchived
            ? Chip(
                label: const Text('Archivé'),
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: scheme.outline),
              )
            : const Icon(Icons.chevron_right),
        onTap: () => context.push(Routes.student(student.id)),
      ),
    );
  }
}
