import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/numbers.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/evaluation.dart';
import '../models/subject.dart';
import '../providers/grade_providers.dart';
import '../services/grade_validator.dart';

/// Création (avec [classroomId]) ou modification (avec [evaluationId]) d'une
/// évaluation.
class EvaluationFormScreen extends ConsumerStatefulWidget {
  const EvaluationFormScreen({this.classroomId, this.evaluationId, super.key});

  final int? classroomId;
  final int? evaluationId;

  @override
  ConsumerState<EvaluationFormScreen> createState() =>
      _EvaluationFormScreenState();
}

class _EvaluationFormScreenState extends ConsumerState<EvaluationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _maxScore = TextEditingController();
  final _coefficient = TextEditingController(text: '1');

  int? _subjectId;
  var _kind = EvaluationKind.assignment;
  DateTime _date = dateOnly(DateTime.now());
  int? _trimester;

  /// Tant que l'enseignant ne choisit pas le trimestre lui-même, il suit la date.
  var _trimesterChosen = false;
  var _initialised = false;
  var _saving = false;

  bool get _editing => widget.evaluationId != null;

  @override
  void dispose() {
    _title.dispose();
    _maxScore.dispose();
    _coefficient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final evaluations = ref.watch(evaluationsProvider);
    final subjects = ref.watch(subjectsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Modifier l’évaluation' : 'Nouvelle évaluation'),
      ),
      body: evaluations.view(
        onRetry: () => ref.invalidate(evaluationsProvider),
        data: (allEvaluations) => subjects.view(
          onRetry: () => ref.invalidate(subjectsProvider),
          data: (allSubjects) => _content(context, allEvaluations, allSubjects),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Evaluation> allEvaluations,
    List<Subject> allSubjects,
  ) {
    Evaluation? existing;
    int? classroomId = widget.classroomId;
    if (_editing) {
      existing = allEvaluations
          .where((e) => e.id == widget.evaluationId)
          .firstOrNull;
      if (existing == null) {
        return const Center(
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Évaluation introuvable',
            message: 'Cette évaluation n’existe plus.',
          ),
        );
      }
      classroomId = allSubjects
          .where((s) => s.id == existing!.subjectId)
          .firstOrNull
          ?.classroomId;
    }
    final subjects = [
      for (final s in allSubjects)
        if (s.classroomId == classroomId) s,
    ];
    if (classroomId == null || subjects.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.menu_book_outlined,
          title: 'Aucune matière',
          message:
              'Ajoutez d’abord les matières de la classe : une évaluation '
              'appartient toujours à une matière.',
          action: classroomId == null
              ? null
              : FilledButton.icon(
                  onPressed: () => context.pushReplacement(
                    Routes.subjectsFor(classroomId: classroomId),
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Définir les matières'),
                ),
        ),
      );
    }

    final settings = ref.watch(settingsProvider);
    final classroom = ref
        .watch(classroomsProvider)
        .value
        ?.where((c) => c.id == classroomId)
        .firstOrNull;
    final periods = settings.periods(
      classroom?.schoolYear ?? settings.schoolYear(DateTime.now()),
    );

    if (!_initialised) {
      _initialised = true;
      if (existing != null) {
        _subjectId = existing.subjectId;
        _title.text = existing.title;
        _kind = existing.kind;
        _date = existing.date;
        _trimester = existing.trimester;
        _trimesterChosen = true;
        _maxScore.text = formatScore(existing.maxScore);
        _coefficient.text = formatScore(existing.coefficient);
      } else {
        _subjectId = subjects.first.id;
        _maxScore.text = '${settings.averageBase}';
        _trimester = periods.trimesterOf(_date) ?? 1;
      }
    }

    final scheme = Theme.of(context).colorScheme;
    return Form(
      key: _formKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                key: const Key('evaluation-subject'),
                initialValue: _subjectId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Matière',
                  helperText: _editing
                      ? 'La matière d’une évaluation ne peut pas être changée.'
                      : null,
                ),
                items: [
                  for (final s in subjects)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: _editing
                    ? null
                    : (value) => setState(() => _subjectId = value),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('evaluation-title'),
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                maxLength: GradeValidator.maxTitleLength,
                decoration: const InputDecoration(
                  labelText: 'Titre',
                  hintText: 'Devoir 1, Composition du 1er trimestre…',
                ),
                validator: GradeValidator.title,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<EvaluationKind>(
                key: const Key('evaluation-kind'),
                initialValue: _kind,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final kind in EvaluationKind.values)
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _kind = value);
                },
              ),
              const SizedBox(height: 16),
              InkWell(
                key: const Key('evaluation-date'),
                onTap: () => _pickDate(periods.trimesterOf),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    suffixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(formatDate(_date)),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                key: ValueKey('evaluation-trimester-$_trimester'),
                initialValue: _trimester,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Trimestre'),
                items: [
                  for (final number in [1, 2, 3])
                    DropdownMenuItem(
                      value: number,
                      child: Text('Trimestre $number'),
                    ),
                ],
                validator: GradeValidator.trimester,
                onChanged: (value) => setState(() {
                  _trimester = value;
                  _trimesterChosen = true;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('evaluation-max'),
                controller: _maxScore,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Barème (note maximale)',
                  helperText: 'Par exemple 10, 20 ou 40.',
                ),
                validator: GradeValidator.maxScoreText,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('evaluation-coefficient'),
                controller: _coefficient,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Coefficient',
                  helperText:
                      'Poids de cette évaluation dans la moyenne de la matière.',
                ),
                validator: GradeValidator.coefficientText,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('evaluation-save'),
                onPressed: _saving ? null : () => _save(),
                icon: _saving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.check),
                label: Text(_editing ? 'Enregistrer' : 'Créer l’évaluation'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(int? Function(DateTime date) trimesterOf) async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 2, 12, 31),
      helpText: 'Date de l’évaluation',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null) return;
    setState(() {
      _date = dateOnly(picked);
      if (!_trimesterChosen) _trimester = trimesterOf(_date) ?? _trimester;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(gradesControllerProvider);
    final draft = EvaluationDraft(
      subjectId: _subjectId!,
      title: _title.text,
      kind: _kind,
      date: _date,
      trimester: _trimester!,
      maxScore: parseDecimal(_maxScore.text)!,
      coefficient: parseDecimal(_coefficient.text)!,
    );
    setState(() => _saving = true);
    int? savedId;
    final ok = await guarded(messenger, () async {
      final saved = _editing
          ? await controller.updateEvaluation(widget.evaluationId!, draft)
          : await controller.createEvaluation(draft);
      savedId = saved.id;
    }, failure: 'L’enregistrement a échoué. Rien n’a été modifié.');
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    if (_editing) {
      showMessage(messenger, 'Évaluation modifiée.');
      router.pop();
    } else {
      showMessage(messenger, 'Évaluation créée. Saisissez les notes.');
      unawaited(router.pushReplacement(Routes.gradeEntry(savedId!)));
    }
  }
}
