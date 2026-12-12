import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../grades/models/subject.dart';
import '../../grades/providers/grade_providers.dart';
import '../models/lesson.dart';
import '../providers/schedule_providers.dart';
import '../services/schedule_validator.dart';
import 'time_field.dart';

/// Création (avec [classroomId] et [weekday] facultatifs) ou modification
/// (avec [lessonId]) d'un cours de l'emploi du temps.
class LessonFormScreen extends ConsumerStatefulWidget {
  const LessonFormScreen({
    this.classroomId,
    this.weekday,
    this.lessonId,
    super.key,
  });

  final int? classroomId;
  final int? weekday;
  final int? lessonId;

  @override
  ConsumerState<LessonFormScreen> createState() => _LessonFormScreenState();
}

class _LessonFormScreenState extends ConsumerState<LessonFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _room = TextEditingController();
  final _note = TextEditingController();

  int? _classroomId;
  var _weekday = 1;
  var _start = 480;
  var _end = 540;
  var _initialised = false;
  var _saving = false;
  String? _error;

  bool get _editing => widget.lessonId != null;

  @override
  void dispose() {
    _title.dispose();
    _room.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    final lessons = ref.watch(lessonsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Modifier le cours' : 'Nouveau cours'),
      ),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (allClasses) => lessons.view(
          onRetry: () => ref.invalidate(lessonsProvider),
          data: (allLessons) => _content(context, allClasses, allLessons),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Classroom> classrooms,
    List<Lesson> lessons,
  ) {
    if (classrooms.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: Icons.class_outlined,
          title: 'Aucune classe',
          message: 'Créez une classe avant d’ajouter un cours.',
        ),
      );
    }
    Lesson? existing;
    if (_editing) {
      existing = lessons.where((l) => l.id == widget.lessonId).firstOrNull;
      if (existing == null) {
        return const Center(
          child: EmptyState(
            icon: Icons.schedule,
            title: 'Cours introuvable',
            message: 'Ce cours n’existe plus.',
          ),
        );
      }
    }
    if (!_initialised) {
      _initialised = true;
      if (existing != null) {
        _classroomId = existing.classroomId;
        _title.text = existing.title;
        _weekday = existing.weekday;
        _start = existing.startMinutes;
        _end = existing.endMinutes;
        _room.text = existing.room ?? '';
        _note.text = existing.note ?? '';
      } else {
        final wanted = widget.classroomId;
        _classroomId = classrooms.any((c) => c.id == wanted)
            ? wanted
            : (classrooms.length == 1 ? classrooms.single.id : null);
        final day = widget.weekday ?? DateTime.now().weekday;
        _weekday = day >= 1 && day <= 6 ? day : 1;
      }
    }

    final subjects = [
      for (final s in ref.watch(subjectsProvider).value ?? const <Subject>[])
        if (s.classroomId == _classroomId) s,
    ];
    final timesError = ScheduleValidator.lessonTimes(_start, _end);
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                key: const Key('lesson-classroom'),
                initialValue: _classroomId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Classe'),
                items: [
                  for (final c in classrooms)
                    DropdownMenuItem(
                      value: c.id,
                      child: Text('${c.name} (${c.schoolYear})'),
                    ),
                ],
                validator: (value) =>
                    value == null ? 'Choisissez une classe.' : null,
                onChanged: (value) => setState(() {
                  _classroomId = value;
                  _error = null;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('lesson-title'),
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                maxLength: ScheduleValidator.maxTitleLength,
                decoration: const InputDecoration(
                  labelText: 'Matière ou titre du cours',
                  hintText: 'Mathématiques, Français…',
                ),
                validator: ScheduleValidator.lessonTitle,
                onChanged: (_) => setState(() => _error = null),
              ),
              if (subjects.isNotEmpty) ...[
                Text(
                  'Matières de la classe (touchez pour remplir) :',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final s in subjects)
                      ActionChip(
                        key: Key('lesson-subject-${s.id}'),
                        label: Text(s.name),
                        onPressed: () => setState(() {
                          _title.text = s.name;
                          _error = null;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                key: const Key('lesson-weekday'),
                initialValue: _weekday,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Jour'),
                items: [
                  for (var day = 1; day <= 7; day++)
                    DropdownMenuItem(
                      value: day,
                      child: Text(capitalizeFirst(weekdayNamesFr[day - 1])),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _weekday = value ?? _weekday;
                  _error = null;
                }),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TimeField(
                      fieldKey: const Key('lesson-start'),
                      label: 'Début',
                      minutes: _start,
                      onChanged: (value) => setState(() {
                        _start = value;
                        if (_end <= _start) {
                          _end = (_start + 60).clamp(0, minutesPerDay);
                        }
                        _error = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TimeField(
                      fieldKey: const Key('lesson-end'),
                      label: 'Fin',
                      minutes: _end,
                      onChanged: (value) => setState(() {
                        _end = value;
                        _error = null;
                      }),
                    ),
                  ),
                ],
              ),
              if (timesError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    timesError,
                    key: const Key('lesson-times-error'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Durée : ${formatDuration(_end - _start)}',
                    key: const Key('lesson-duration'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('lesson-room'),
                controller: _room,
                maxLength: ScheduleValidator.maxRoomLength,
                decoration: const InputDecoration(
                  labelText: 'Salle (facultatif)',
                ),
                validator: ScheduleValidator.room,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('lesson-note'),
                controller: _note,
                maxLength: ScheduleValidator.maxNoteLength,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (facultatif)',
                ),
                validator: ScheduleValidator.note,
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Card(
                  key: const Key('lesson-error'),
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('lesson-save'),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.check),
                label: Text(_editing ? 'Enregistrer' : 'Ajouter le cours'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (ScheduleValidator.lessonTimes(_start, _end) != null) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(scheduleControllerProvider);
    final draft = LessonDraft(
      classroomId: _classroomId!,
      title: _title.text,
      weekday: _weekday,
      startMinutes: _start,
      endMinutes: _end,
      room: _room.text,
      note: _note.text,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_editing) {
        await controller.updateLesson(widget.lessonId!, draft);
      } else {
        await controller.createLesson(draft);
      }
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
      return;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(
        messenger,
        'L’enregistrement a échoué. Rien n’a été modifié.',
      );
      return;
    }
    if (!mounted) return;
    showMessage(messenger, _editing ? 'Cours modifié.' : 'Cours ajouté.');
    router.pop();
  }
}
