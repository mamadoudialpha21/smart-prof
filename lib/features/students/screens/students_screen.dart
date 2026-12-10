import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/student.dart';
import '../providers/student_providers.dart';
import '../services/student_list.dart';
import '../widgets/student_tile.dart';

/// Liste des élèves. Avec [classroomId], uniquement ceux d'une classe.
class StudentsScreen extends ConsumerStatefulWidget {
  const StudentsScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  ConsumerState<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends ConsumerState<StudentsScreen> {
  final _search = TextEditingController();
  int? _classroomId;
  ArchiveFilter _archive = ArchiveFilter.active;
  StudentSort _sort = StudentSort.name;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final students = ref.watch(studentsProvider);
    final classrooms = ref.watch(classroomsProvider);
    final fixed = widget.classroomId;
    final fixedName = fixed == null
        ? null
        : classrooms.value?.where((c) => c.id == fixed).firstOrNull?.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(fixedName == null ? 'Élèves' : 'Élèves • $fixedName'),
        actions: [
          PopupMenuButton<StudentSort>(
            tooltip: 'Trier',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: StudentSort.name,
                child: Text('Trier par nom'),
              ),
              PopupMenuItem(
                value: StudentSort.matricule,
                child: Text('Trier par matricule'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: classrooms.value?.isNotEmpty ?? false
          ? FloatingActionButton.extended(
              heroTag: 'new-student-${fixed ?? 'all'}',
              onPressed: () => context.push(
                fixed != null
                    ? Routes.newStudentIn(fixed)
                    : (_classroomId != null
                          ? Routes.newStudentIn(_classroomId!)
                          : Routes.newStudent),
              ),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Nouvel élève'),
            )
          : null,
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (allClasses) {
          if (allClasses.isEmpty) return const _NoClassroom();
          return students.view(
            onRetry: () => ref.invalidate(studentsProvider),
            data: (all) => _content(allClasses, all),
          );
        },
      ),
    );
  }

  Widget _content(List<Classroom> classes, List<Student> all) {
    final fixed = widget.classroomId;
    final byId = {for (final c in classes) c.id: c};
    // La classe filtrée peut avoir été supprimée entre-temps.
    final chosen = byId.containsKey(_classroomId) ? _classroomId : null;
    final classroomId = fixed ?? chosen;
    final visible = filterStudents(
      all,
      query: _search.text,
      classroomId: classroomId,
      archive: _archive,
      sort: _sort,
    );
    final counts = StudentCounts.of(visible);
    final anyStudent = all.any((s) => fixed == null || s.classroomId == fixed);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                key: const Key('student-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Nom, prénom, matricule ou parent',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer la recherche',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
            if (fixed == null && classes.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: DropdownButtonFormField<int?>(
                  key: const Key('student-class-filter'),
                  initialValue: chosen,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Classe'),
                  items: [
                    const DropdownMenuItem<int?>(
                      child: Text('Toutes les classes'),
                    ),
                    for (final c in classes)
                      DropdownMenuItem<int?>(
                        value: c.id,
                        child: Text('${c.name} (${c.schoolYear})'),
                      ),
                  ],
                  onChanged: (value) => setState(() => _classroomId = value),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final (filter, label) in const [
                    (ArchiveFilter.active, 'Actifs'),
                    (ArchiveFilter.archived, 'Archivés'),
                    (ArchiveFilter.all, 'Tous'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _archive == filter,
                        onSelected: (_) => setState(() => _archive = filter),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${counts.total} élève${counts.total > 1 ? 's' : ''} • '
                  '${counts.boys} garçon${counts.boys > 1 ? 's' : ''} • '
                  '${counts.girls} fille${counts.girls > 1 ? 's' : ''}',
                  key: const Key('student-counts'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? SingleChildScrollView(
                      child: anyStudent
                          ? const EmptyState(
                              icon: Icons.search_off,
                              title: 'Aucun résultat',
                              message:
                                  'Aucun élève ne correspond à la recherche '
                                  'ou aux filtres.',
                            )
                          : const EmptyState(
                              icon: Icons.person_add_alt_1,
                              title: 'Aucun élève',
                              message:
                                  'Appuyez sur « Nouvel élève » pour ajouter '
                                  'le premier.',
                            ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: visible.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final student = visible[index];
                        return StudentTile(
                          student: student,
                          classroomName: fixed == null
                              ? byId[student.classroomId]?.name
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoClassroom extends StatelessWidget {
  const _NoClassroom();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: EmptyState(
          icon: Icons.class_outlined,
          title: 'Créez d’abord une classe',
          message: 'Chaque élève appartient à une classe.',
          action: FilledButton.icon(
            onPressed: () => context.push(Routes.newClassroom),
            icon: const Icon(Icons.add),
            label: const Text('Créer une classe'),
          ),
        ),
      ),
    );
  }
}
