import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utilities/app_exception.dart';
import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/calendar_event.dart';
import '../models/lesson.dart';
import '../providers/schedule_providers.dart';
import '../services/agenda.dart';
import '../services/schedule_validator.dart';
import 'time_field.dart';

/// Création (avec [initialDay]) ou modification (avec [eventId]) d'un
/// événement du calendrier.
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({this.initialDay, this.eventId, super.key});

  final DateTime? initialDay;
  final int? eventId;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();

  var _category = EventCategory.meeting;
  int? _classroomId;
  late DateTime _startDate;
  late DateTime _endDate;
  var _multiDay = false;
  var _allDay = true;
  var _startMinutes = 480;
  var _endMinutes = 540;
  var _initialised = false;
  var _saving = false;
  String? _error;

  bool get _editing => widget.eventId != null;

  @override
  void initState() {
    super.initState();
    _startDate = dateOnly(widget.initialDay ?? DateTime.now());
    _endDate = _startDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(eventsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Modifier l’événement' : 'Nouvel événement'),
        actions: [
          if (_editing)
            IconButton(
              key: const Key('event-delete'),
              tooltip: 'Supprimer l’événement',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      // Les cours et les classes servent à détecter les chevauchements à
      // l'enregistrement : on attend qu'ils soient chargés plutôt que de
      // risquer de les croire vides.
      body: ref
          .watch(classroomsProvider)
          .view(
            onRetry: () => ref.invalidate(classroomsProvider),
            data: (_) => ref
                .watch(lessonsProvider)
                .view(
                  onRetry: () => ref.invalidate(lessonsProvider),
                  data: (_) => events.view(
                    onRetry: () => ref.invalidate(eventsProvider),
                    data: (all) => _content(context, all),
                  ),
                ),
          ),
    );
  }

  Widget _content(BuildContext context, List<CalendarEvent> events) {
    CalendarEvent? existing;
    if (_editing) {
      existing = events.where((e) => e.id == widget.eventId).firstOrNull;
      if (existing == null) {
        return const Center(
          child: EmptyState(
            icon: Icons.event_busy_outlined,
            title: 'Événement introuvable',
            message: 'Cet événement n’existe plus.',
          ),
        );
      }
    }
    if (!_initialised) {
      _initialised = true;
      if (existing != null) {
        _title.text = existing.title;
        _description.text = existing.description ?? '';
        _category = existing.category;
        _classroomId = existing.classroomId;
        _startDate = existing.startDate;
        _endDate = existing.endDate;
        _multiDay = existing.multiDay;
        _allDay = existing.allDay;
        _startMinutes = existing.startMinutes ?? 480;
        _endMinutes = existing.endMinutes ?? 540;
      }
    }

    final classrooms =
        ref.watch(classroomsProvider).value ?? const <Classroom>[];
    final classIds = {for (final c in classrooms) c.id};
    final theme = Theme.of(context);
    final timesError = _allDay || _multiDay
        ? null
        : ScheduleValidator.lessonTimes(_startMinutes, _endMinutes);

    return Form(
      key: _formKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('event-title'),
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                maxLength: ScheduleValidator.maxEventTitleLength,
                decoration: const InputDecoration(
                  labelText: 'Titre',
                  hintText: 'Réunion des parents, Composition…',
                ),
                validator: ScheduleValidator.eventTitle,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<EventCategory>(
                key: const Key('event-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final category in EventCategory.values)
                    DropdownMenuItem(
                      value: category,
                      child: Text(category.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                key: const Key('event-classroom'),
                initialValue: classIds.contains(_classroomId)
                    ? _classroomId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Classe concernée',
                  helperText:
                      'Laissez « Toutes » si l’événement concerne tout le monde.',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Toutes les classes'),
                  ),
                  for (final c in classrooms)
                    DropdownMenuItem<int?>(
                      value: c.id,
                      child: Text('${c.name} (${c.schoolYear})'),
                    ),
                ],
                onChanged: (value) => setState(() => _classroomId = value),
              ),
              const SizedBox(height: 16),
              InkWell(
                key: const Key('event-start-date'),
                onTap: () => _pickDate(start: true),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _multiDay ? 'Du' : 'Date',
                    suffixIcon: const Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(formatDate(_startDate)),
                ),
              ),
              SwitchListTile(
                key: const Key('event-multiday'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Sur plusieurs jours'),
                subtitle: const Text('Vacances, stage, semaine d’examens…'),
                value: _multiDay,
                onChanged: (value) => setState(() {
                  _multiDay = value;
                  _error = null;
                  if (value) {
                    _allDay = true;
                    if (!_endDate.isAfter(_startDate)) {
                      _endDate = _startDate.add(const Duration(days: 1));
                    }
                  } else {
                    _endDate = _startDate;
                  }
                }),
              ),
              if (_multiDay)
                InkWell(
                  key: const Key('event-end-date'),
                  onTap: () => _pickDate(start: false),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Au',
                      suffixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    child: Text(formatDate(_endDate)),
                  ),
                )
              else ...[
                SwitchListTile(
                  key: const Key('event-allday'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Toute la journée'),
                  value: _allDay,
                  onChanged: (value) => setState(() {
                    _allDay = value;
                    _error = null;
                  }),
                ),
                if (!_allDay) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TimeField(
                          fieldKey: const Key('event-start-time'),
                          label: 'Début',
                          minutes: _startMinutes,
                          onChanged: (value) => setState(() {
                            _startMinutes = value;
                            if (_endMinutes <= _startMinutes) {
                              _endMinutes = (_startMinutes + 60).clamp(
                                0,
                                minutesPerDay,
                              );
                            }
                          }),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TimeField(
                          fieldKey: const Key('event-end-time'),
                          label: 'Fin',
                          minutes: _endMinutes,
                          onChanged: (value) =>
                              setState(() => _endMinutes = value),
                        ),
                      ),
                    ],
                  ),
                  if (timesError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        timesError,
                        key: const Key('event-times-error'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ],
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('event-description'),
                controller: _description,
                maxLength: ScheduleValidator.maxDescriptionLength,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (facultatif)',
                ),
                validator: ScheduleValidator.description,
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Card(
                  key: const Key('event-error'),
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('event-save'),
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
                label: Text(_editing ? 'Enregistrer' : 'Ajouter l’événement'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool start}) async {
    final today = dateOnly(DateTime.now());
    final current = start ? _startDate : _endDate;
    DateTime earliest(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
    DateTime latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: earliest(DateTime(today.year - 2), _startDate),
      lastDate: latest(DateTime(today.year + 3, 12, 31), _endDate),
      helpText: start ? 'Date de début' : 'Date de fin',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null) return;
    final day = dateOnly(picked);
    setState(() {
      _error = null;
      if (start) {
        _startDate = day;
        if (!_multiDay || _endDate.isBefore(day)) _endDate = day;
      } else {
        _endDate = day.isBefore(_startDate) ? _startDate : day;
      }
    });
  }

  EventDraft _draft() => EventDraft(
    title: _title.text,
    category: _category,
    startDate: _startDate,
    endDate: _multiDay ? _endDate : _startDate,
    startMinutes: _allDay || _multiDay ? null : _startMinutes,
    endMinutes: _allDay || _multiDay ? null : _endMinutes,
    classroomId: _classroomId,
    description: _description.text,
  );

  /// Chevauchement avec un cours ou un autre événement : on prévient, mais
  /// l'enseignant garde le dernier mot (une réunion peut remplacer un cours).
  Future<bool> _confirmOverlaps(List<String> overlaps) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chevauchement d’horaires'),
        content: Text(
          'Cet événement chevauche :\n\n'
          '${overlaps.map((o) => '• $o').join('\n')}\n\n'
          'Voulez-vous l’enregistrer quand même ?',
        ),
        actions: [
          TextButton(
            key: const Key('event-conflict-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Modifier l’horaire'),
          ),
          FilledButton(
            key: const Key('event-conflict-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enregistrer quand même'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_allDay && !_multiDay) {
      if (ScheduleValidator.lessonTimes(_startMinutes, _endMinutes) != null) {
        return;
      }
    }
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(scheduleControllerProvider);
    final draft = _draft();

    final lessons = ref.read(lessonsProvider).value ?? const <Lesson>[];
    final events = ref.read(eventsProvider).value ?? const <CalendarEvent>[];
    final names = {
      for (final c in ref.read(classroomsProvider).value ?? const <Classroom>[])
        c.id: c.name,
    };
    final candidate = CalendarEvent(
      id: widget.eventId ?? 0,
      title: collapseSpaces(draft.title),
      category: draft.category,
      startDate: draft.startDate,
      endDate: draft.endDate,
      startMinutes: draft.startMinutes,
      endMinutes: draft.endMinutes,
      classroomId: draft.classroomId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final overlaps = eventConflicts(
      candidate,
      lessons: lessons,
      events: events,
      classNames: names,
    );
    if (overlaps.isNotEmpty && !await _confirmOverlaps(overlaps)) return;
    if (!mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_editing) {
        await controller.updateEvent(widget.eventId!, draft);
      } else {
        await controller.createEvent(draft);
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
    showMessage(
      messenger,
      _editing ? 'Événement modifié.' : 'Événement ajouté.',
    );
    router.pop();
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(scheduleControllerProvider);
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer l’événement ?',
      message: '« ${_title.text.trim()} » sera supprimé définitivement.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    final ok = await guarded(
      messenger,
      () => controller.deleteEvent(widget.eventId!),
      success: 'Événement supprimé.',
      failure: 'La suppression a échoué. Réessayez.',
    );
    if (ok && mounted) router.pop();
  }
}
