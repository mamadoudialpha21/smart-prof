import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';

/// Page qui travaille sur une classe : la classe est imposée par l'adresse
/// (depuis la fiche d'une classe) ou choisie ici (depuis la page Suivi).
class ClassroomScaffold extends ConsumerStatefulWidget {
  const ClassroomScaffold({
    required this.title,
    required this.classroomId,
    required this.bodyBuilder,
    this.actionsBuilder,
    this.floatingActionButtonBuilder,
    super.key,
  });

  final String title;

  /// `null` : l'enseignant choisit la classe sur la page.
  final int? classroomId;

  final Widget Function(BuildContext context, Classroom classroom) bodyBuilder;

  final List<Widget> Function(BuildContext context, Classroom? classroom)?
  actionsBuilder;

  final Widget? Function(BuildContext context, Classroom classroom)?
  floatingActionButtonBuilder;

  @override
  ConsumerState<ClassroomScaffold> createState() => _ClassroomScaffoldState();
}

class _ClassroomScaffoldState extends ConsumerState<ClassroomScaffold> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.classroomId;
  }

  Classroom? _resolve(List<Classroom> classes) {
    final id = _selected;
    if (id != null) return classes.where((c) => c.id == id).firstOrNull;
    return classes.length == 1 ? classes.single : null;
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    final classroom = _resolve(classrooms.value ?? const <Classroom>[]);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: widget.actionsBuilder?.call(context, classroom),
      ),
      floatingActionButton: classroom == null
          ? null
          : widget.floatingActionButtonBuilder?.call(context, classroom),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (all) => _content(context, all, classroom),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Classroom> all,
    Classroom? classroom,
  ) {
    if (all.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.class_outlined,
          title: 'Aucune classe',
          message: 'Créez une classe pour gérer les notes.',
          action: FilledButton.icon(
            onPressed: () => context.push(Routes.newClassroom),
            icon: const Icon(Icons.add),
            label: const Text('Créer une classe'),
          ),
        ),
      );
    }
    final chooses = widget.classroomId == null && all.length > 1;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: chooses
                  ? DropdownButtonFormField<int>(
                      key: const Key('grades-classroom'),
                      initialValue: classroom?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Classe'),
                      items: [
                        for (final c in all)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text('${c.name} (${c.schoolYear})'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _selected = value);
                      },
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        classroom == null
                            ? 'Classe introuvable'
                            : '${classroom.name} (${classroom.schoolYear})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
            ),
            Expanded(
              child: classroom == null
                  ? Center(
                      child: EmptyState(
                        icon: Icons.class_outlined,
                        title: chooses
                            ? 'Choisissez une classe'
                            : 'Classe introuvable',
                        message: chooses
                            ? 'Le contenu s’affichera ici.'
                            : 'Cette classe n’existe plus.',
                      ),
                    )
                  : widget.bodyBuilder(context, classroom),
            ),
          ],
        ),
      ),
    );
  }
}
