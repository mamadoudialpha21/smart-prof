import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/numbers.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/subject.dart';
import '../providers/grade_providers.dart';
import '../services/grade_validator.dart';
import '../widgets/classroom_scaffold.dart';

/// Matières et coefficients d'une classe.
class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClassroomScaffold(
      title: 'Matières et coefficients',
      classroomId: classroomId,
      actionsBuilder: (context, classroom) => [
        if (classroom != null)
          PopupMenuButton<String>(
            key: const Key('subjects-menu'),
            tooltip: 'Plus d’actions',
            onSelected: (_) => _copy(context, ref, classroom),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'copy',
                child: Text('Copier depuis une autre classe'),
              ),
            ],
          ),
      ],
      floatingActionButtonBuilder: (context, classroom) =>
          FloatingActionButton.extended(
            key: const Key('subject-add'),
            onPressed: () => _edit(context, ref, classroom),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une matière'),
          ),
      bodyBuilder: (context, classroom) => _Body(
        classroom: classroom,
        onAdd: () => _edit(context, ref, classroom),
        onCopy: () => _copy(context, ref, classroom),
        onEdit: (subject) => _edit(context, ref, classroom, subject),
        onDelete: (subject) => _delete(context, ref, subject),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Classroom classroom, [
    Subject? subject,
  ]) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(gradesControllerProvider);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _SubjectDialog(
        subject: subject,
        onSave: (name, coefficient) {
          final draft = SubjectDraft(
            classroomId: classroom.id,
            name: name,
            coefficient: coefficient,
          );
          return subject == null
              ? controller.createSubject(draft)
              : controller.updateSubject(subject.id, draft);
        },
      ),
    );
    if (saved ?? false) {
      showMessage(
        messenger,
        subject == null ? 'Matière ajoutée.' : 'Matière modifiée.',
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(gradesControllerProvider);
    final impact = await controller.subjectImpact(subject.id);
    if (!context.mounted) return;
    final lost = impact.describe();
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer la matière ?',
      message:
          'La matière « ${subject.name} » sera supprimée définitivement'
          '${lost == null ? '.' : ', avec : $lost.'}\n\n'
          'Cette action est irréversible.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    await guarded(
      messenger,
      () => controller.deleteSubject(subject.id),
      success: 'Matière supprimée.',
      failure: 'La suppression a échoué. Réessayez.',
    );
  }

  Future<void> _copy(
    BuildContext context,
    WidgetRef ref,
    Classroom target,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(gradesControllerProvider);
    final classes = ref.read(classroomsProvider).value ?? const <Classroom>[];
    final subjects = ref.read(subjectsProvider).value ?? const <Subject>[];
    final sources = [
      for (final c in classes)
        if (c.id != target.id && subjects.any((s) => s.classroomId == c.id)) c,
    ];
    if (sources.isEmpty) {
      showMessage(messenger, 'Aucune autre classe n’a de matières à copier.');
      return;
    }
    final source = await showDialog<Classroom>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Copier les matières de…'),
        children: [
          for (final c in sources)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(c),
              child: Text('${c.name} (${c.schoolYear})'),
            ),
        ],
      ),
    );
    if (source == null) return;
    late int copied;
    final ok = await guarded(
      messenger,
      () async => copied = await controller.copySubjects(source.id, target.id),
      failure: 'La copie a échoué. Réessayez.',
    );
    if (!ok) return;
    showMessage(
      messenger,
      copied == 0
          ? 'Toutes ces matières existent déjà dans cette classe.'
          : '$copied matière${copied > 1 ? 's' : ''} ajoutée'
                '${copied > 1 ? 's' : ''}.',
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.classroom,
    required this.onAdd,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  final Classroom classroom;
  final VoidCallback onAdd;
  final VoidCallback onCopy;
  final void Function(Subject subject) onEdit;
  final void Function(Subject subject) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsProvider);
    final evaluations = ref.watch(evaluationsProvider).value ?? const [];
    return subjects.view(
      onRetry: () => ref.invalidate(subjectsProvider),
      data: (all) {
        final mine = [
          for (final s in all)
            if (s.classroomId == classroom.id) s,
        ];
        if (mine.isEmpty) {
          return Center(
            child: EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'Aucune matière',
              message:
                  'Ajoutez les matières de cette classe avec leur '
                  'coefficient avant de saisir des notes.',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter une matière'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onCopy,
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Copier d’une autre classe'),
                  ),
                ],
              ),
            ),
          );
        }
        final total = mine.fold<double>(0, (sum, s) => sum + s.coefficient);
        return PageBody(
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.functions),
                title: Text(
                  '${mine.length} matière${mine.length > 1 ? 's' : ''}',
                ),
                subtitle: Text(
                  'Total des coefficients : ${formatScore(total)}',
                  key: const Key('subjects-total'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final subject in mine)
              Card(
                child: ListTile(
                  key: Key('subject-${subject.id}'),
                  title: Text(subject.name),
                  subtitle: Text(
                    'Coefficient ${formatScore(subject.coefficient)} • '
                    '${_evaluationCount(evaluations.where((e) => e.subjectId == subject.id).length)}',
                  ),
                  onTap: () => onEdit(subject),
                  trailing: IconButton(
                    key: Key('subject-delete-${subject.id}'),
                    tooltip: 'Supprimer',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => onDelete(subject),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _evaluationCount(int count) => count == 0
      ? 'aucune évaluation'
      : '$count évaluation${count > 1 ? 's' : ''}';
}

/// Fenêtre d'ajout ou de modification. Elle reste ouverte et affiche le
/// message si l'enregistrement est refusé (nom déjà utilisé, par exemple).
class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog({required this.onSave, this.subject});

  final Subject? subject;
  final Future<void> Function(String name, double coefficient) onSave;

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  late final TextEditingController _name;
  late final TextEditingController _coefficient;
  String? _nameError;
  String? _coefficientError;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final subject = widget.subject;
    _name = TextEditingController(text: subject?.name ?? '');
    _coefficient = TextEditingController(
      text: subject == null ? '1' : formatScore(subject.coefficient),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _coefficient.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nameError = GradeValidator.subjectName(_name.text);
    final coefficientError = GradeValidator.coefficientText(_coefficient.text);
    setState(() {
      _nameError = nameError;
      _coefficientError = coefficientError;
      _error = null;
    });
    if (nameError != null || coefficientError != null) return;

    setState(() => _busy = true);
    try {
      await widget.onSave(_name.text, parseDecimal(_coefficient.text)!);
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'L’enregistrement a échoué. Rien n’a été modifié.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(
        widget.subject == null ? 'Nouvelle matière' : 'Modifier la matière',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('subject-name'),
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: GradeValidator.maxNameLength,
              decoration: InputDecoration(
                labelText: 'Nom de la matière',
                errorText: _nameError,
              ),
            ),
            TextField(
              key: const Key('subject-coefficient'),
              controller: _coefficient,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Coefficient',
                helperText: 'Plus il est élevé, plus la matière compte.',
                errorText: _coefficientError,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('subject-error'),
                style: TextStyle(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('subject-save'),
          onPressed: _busy ? null : _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
