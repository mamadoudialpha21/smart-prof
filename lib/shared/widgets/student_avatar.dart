import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/photo_store.dart';
import '../../features/students/models/student.dart';

/// Photo de l'élève, ou ses initiales s'il n'en a pas.
class StudentAvatar extends ConsumerWidget {
  const StudentAvatar({required this.student, this.radius = 24, super.key});

  final Student student;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final file = ref.watch(photoStoreProvider).fileFor(student.photo);
    final hasPhoto = file != null && file.existsSync();
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primary.withValues(alpha: 0.14),
      foregroundImage: hasPhoto ? FileImage(file) : null,
      child: Text(
        student.initials,
        style: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.7,
        ),
      ),
    );
  }
}
