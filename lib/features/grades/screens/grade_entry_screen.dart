import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/numbers.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../students/models/student.dart';
import '../../students/providers/student_providers.dart';
import '../../students/services/student_list.dart';
import '../models/evaluation.dart';
import '../models/grade.dart';
import '../models/subject.dart';
import '../providers/grade_providers.dart';
import '../services/grade_validator.dart';

/// Saisie des notes d'une évaluation, élève par élève.
///
/// Une case vide veut dire « pas de note » (élève absent, par exemple) : ce
/// n'est jamais un zéro.
class GradeEntryScreen extends ConsumerWidget {
  const GradeEntryScreen({required this.evaluationId, super.key});

  final int evaluationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evaluations = ref.watch(evaluationsProvider);
    final subjects = ref.watch(subjectsProvider);
    final grades = ref.watch(evaluationGradesProvider(evaluationId));
    final students = ref.watch(studentsProvider);
    final classrooms = ref.watch(classroomsProvider);

    Widget plain(Widget child) => Scaffold(
      appBar: AppBar(title: const Text('Saisie des notes')),
      body: child,
    );

    final sources = <AsyncValue<Object?>>[
      evaluations,
      subjects,
      grades,
      students,
      classrooms,
    ];
    if (sources.any((source) => source.hasError)) {
      return plain(
        ErrorView(
          onRetry: () {
            ref
              ..invalidate(evaluationsProvider)
              ..invalidate(subjectsProvider)
              ..invalidate(evaluationGradesProvider(evaluationId))
              ..invalidate(studentsProvider)
              ..invalidate(classroomsProvider);
          },
        ),
      );
    }
    final allEvaluations = evaluations.value;
    final allSubjects = subjects.value;
    final existing = grades.value;
    final allStudents = students.value;
    final allClassrooms = classrooms.value;
    if (allEvaluations == null ||
        allSubjects == null ||
        existing == null ||
        allStudents == null ||
        allClassrooms == null) {
      return plain(const Center(child: CircularProgressIndicator()));
    }

    final evaluation = allEvaluations
        .where((e) => e.id == evaluationId)
        .firstOrNull;
    final subject = evaluation == null
        ? null
        : allSubjects.where((s) => s.id == evaluation.subjectId).firstOrNull;
    final classroom = subject == null
        ? null
        : allClassrooms.where((c) => c.id == subject.classroomId).firstOrNull;
    if (evaluation == null || subject == null || classroom == null) {
      return plain(
        const Center(
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: 'Évaluation introuvable',
            message: 'Cette évaluation n’existe plus.',
          ),
        ),
      );
    }

    final roster = filterStudents(allStudents, classroomId: classroom.id);
    return _GradeEntryForm(
      evaluation: evaluation,
      subject: subject,
      classroom: classroom,
      roster: roster,
      existing: existing,
    );
  }
}

class _GradeEntryForm extends ConsumerStatefulWidget {
  const _GradeEntryForm({
    required this.evaluation,
    required this.subject,
    required this.classroom,
    required this.roster,
    required this.existing,
  });

  final Evaluation evaluation;
  final Subject subject;
  final Classroom classroom;
  final List<Student> roster;
  final List<Grade> existing;

  @override
  ConsumerState<_GradeEntryForm> createState() => _GradeEntryFormState();
}

class _GradeEntryFormState extends ConsumerState<_GradeEntryForm> {
  final _controllers = <int, TextEditingController>{};
  final _comments = <int, String>{};
  var _dirty = false;
  var _saving = false;

  double get _max => widget.evaluation.maxScore;

  @override
  void initState() {
    super.initState();
    for (final grade in widget.existing) {
      _controllers[grade.studentId] = TextEditingController(
        text: formatScore(grade.score),
      );
      final comment = grade.comment;
      if (comment != null && comment.isNotEmpty) {
        _comments[grade.studentId] = comment;
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(int studentId) =>
      _controllers.putIfAbsent(studentId, TextEditingController.new);

  String? _errorFor(int studentId) =>
      GradeValidator.scoreText(_controllerFor(studentId).text, _max);

  bool _hasText(int studentId) =>
      _controllerFor(studentId).text.trim().isNotEmpty;

  Future<void> _editComment(Student student) async {
    final comment = await showDialog<String>(
      context: context,
      builder: (context) => _CommentDialog(
        studentName: student.fullName,
        initial: _comments[student.id] ?? '',
      ),
    );
    if (comment == null) return;
    setState(() {
      if (comment.isEmpty) {
        _comments.remove(student.id);
      } else {
        _comments[student.id] = comment;
      }
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final entries = <GradeEntry>[];
    var invalid = false;
    for (final student in widget.roster) {
      if (_errorFor(student.id) != null) {
        invalid = true;
        continue;
      }
      final text = _controllerFor(student.id).text;
      final score = text.trim().isEmpty ? null : parseDecimal(text);
      entries.add(
        GradeEntry(
          studentId: student.id,
          score: score,
          comment: score == null ? null : _comments[student.id],
        ),
      );
    }
    if (invalid) {
      showMessage(
        messenger,
        'Corrigez les notes signalées en rouge avant d’enregistrer.',
      );
      return;
    }
    setState(() => _saving = true);
    final ok = await guarded(
      messenger,
      () => ref
          .read(gradesControllerProvider)
          .saveGrades(widget.evaluation.id, entries),
      success: 'Notes enregistrées.',
      failure: 'L’enregistrement a échoué. Aucune note n’a été modifiée.',
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _dirty = false;
    });
    if (ok) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final evaluation = widget.evaluation;
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmAction(
          context,
          title: 'Quitter sans enregistrer ?',
          message:
              'Les notes saisies depuis le dernier enregistrement seront '
              'perdues.',
          confirmLabel: 'Quitter',
        );
        if (leave && context.mounted) GoRouter.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(evaluation.title, overflow: TextOverflow.ellipsis),
              Text(
                '${widget.subject.name} • sur ${formatScore(_max)} • '
                'coef. ${formatScore(evaluation.coefficient)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        body: widget.roster.isEmpty
            ? Center(
                child: EmptyState(
                  icon: Icons.groups_outlined,
                  title: 'Aucun élève',
                  message:
                      'La classe ${widget.classroom.name} n’a pas encore '
                      'd’élève actif. Ajoutez des élèves pour saisir leurs notes.',
                  action: FilledButton.icon(
                    onPressed: () =>
                        context.push(Routes.newStudentIn(widget.classroom.id)),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Ajouter un élève'),
                  ),
                ),
              )
            : _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final scores = <double>[];
    for (final student in widget.roster) {
      if (_hasText(student.id) && _errorFor(student.id) == null) {
        scores.add(parseDecimal(_controllerFor(student.id).text)!);
      }
    }
    final roster = widget.roster;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            _StatsCard(max: _max, scores: scores, total: roster.length),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: roster.length,
                itemBuilder: (context, index) =>
                    _row(context, index, roster[index]),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('grades-save'),
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check),
                    label: const Text('Enregistrer les notes'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int index, Student student) {
    final controller = _controllerFor(student.id);
    final error = _errorFor(student.id);
    final hasComment = _comments.containsKey(student.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text('${index + 1}'),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(student.fullName, maxLines: 2),
            ),
          ),
          IconButton(
            key: Key('grade-comment-${student.id}'),
            tooltip: _hasText(student.id)
                ? 'Commentaire'
                : 'Saisissez d’abord la note',
            icon: Icon(hasComment ? Icons.comment : Icons.comment_outlined),
            onPressed: _hasText(student.id) && error == null
                ? () => _editComment(student)
                : null,
          ),
          SizedBox(
            width: 128,
            child: TextField(
              key: Key('grade-${student.id}'),
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
              ],
              textAlign: TextAlign.end,
              textInputAction: index == widget.roster.length - 1
                  ? TextInputAction.done
                  : TextInputAction.next,
              decoration: InputDecoration(
                isDense: true,
                hintText: '—',
                suffixText: '/ ${formatScore(_max)}',
                errorText: error,
                errorMaxLines: 2,
              ),
              onChanged: (_) => setState(() => _dirty = true),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.max,
    required this.scores,
    required this.total,
  });

  final double max;
  final List<double> scores;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final average = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;
    final highest = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a > b ? a : b);
    final lowest = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a < b ? a : b);
    Widget cell(String label, String value, {Key? key}) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            key: key,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Row(
          children: [
            cell(
              'Saisies',
              '${scores.length}/$total',
              key: const Key('stat-count'),
            ),
            cell(
              'Moyenne',
              formatAverage(average),
              key: const Key('stat-average'),
            ),
            cell(
              'Plus haute',
              formatAverage(highest),
              key: const Key('stat-highest'),
            ),
            cell(
              'Plus basse',
              formatAverage(lowest),
              key: const Key('stat-lowest'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentDialog extends StatefulWidget {
  const _CommentDialog({required this.studentName, required this.initial});

  final String studentName;
  final String initial;

  @override
  State<_CommentDialog> createState() => _CommentDialogState();
}

class _CommentDialogState extends State<_CommentDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = GradeValidator.comment(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Commentaire — ${widget.studentName}'),
      content: TextField(
        key: const Key('comment-field'),
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        maxLength: GradeValidator.maxCommentLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: 'Remarque sur cette note (facultatif)',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('comment-save'),
          onPressed: _submit,
          child: const Text('Valider'),
        ),
      ],
    );
  }
}
