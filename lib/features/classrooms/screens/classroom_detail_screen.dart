import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_body.dart';
import '../models/classroom.dart';
import '../providers/classroom_providers.dart';
import '../services/classroom_repository.dart';

/// Fiche détaillée d'une classe.
class ClassroomDetailScreen extends ConsumerWidget {
  const ClassroomDetailScreen({required this.classroomId, super.key});

  final int classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classrooms = ref.watch(classroomsProvider);
    return classrooms.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(onRetry: () => ref.invalidate(classroomsProvider)),
      ),
      data: (all) {
        for (final classroom in all) {
          if (classroom.id == classroomId) {
            return _detail(context, ref, classroom);
          }
        }
        return Scaffold(
          appBar: AppBar(),
          body: const Center(
            child: EmptyState(
              icon: Icons.help_outline,
              title: 'Classe introuvable',
              message: 'Cette classe n’existe plus.',
            ),
          ),
        );
      },
    );
  }

  Widget _detail(BuildContext context, WidgetRef ref, Classroom classroom) {
    final capacity = classroom.capacity;
    final description = classroom.description;
    return Scaffold(
      appBar: AppBar(
        title: Text(classroom.name),
        actions: [
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.editClassroom(classroom.id)),
          ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref, classroom),
          ),
        ],
      ),
      body: PageBody(
        children: [
          Card(
            child: Column(
              children: [
                _info(Icons.stairs_outlined, 'Niveau', classroom.level),
                _info(
                  Icons.event_outlined,
                  'Année scolaire',
                  classroom.schoolYear,
                ),
                _info(
                  Icons.groups_outlined,
                  'Effectif prévu',
                  capacity == null ? 'Non renseigné' : '$capacity élèves',
                ),
                if (description != null)
                  _info(Icons.notes_outlined, 'Description', description),
                _info(
                  Icons.history,
                  'Dernière modification',
                  formatDate(classroom.updatedAt),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.schedule),
              title: Text('Élèves et statistiques de la classe'),
              subtitle: Text('Pas encore disponibles : prévus à l’étape 3.'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) =>
      ListTile(leading: Icon(icon), title: Text(label), subtitle: Text(value));

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Classroom classroom,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final notifier = ref.read(classroomsProvider.notifier);

    final confirmed = await confirmAction(
      context,
      title: 'Supprimer la classe ?',
      message:
          'La classe « ${classroom.name} » (${classroom.schoolYear}) sera '
          'supprimée définitivement.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;

    try {
      await notifier.remove(classroom.id);
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(Routes.classrooms);
      }
      showMessage(messenger, 'Classe supprimée.');
    } on ClassroomException catch (error) {
      showMessage(messenger, error.message);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      showMessage(messenger, 'La suppression a échoué. Réessayez.');
    }
  }
}
