import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/student_avatar.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../students/models/student.dart';
import '../../students/providers/student_providers.dart';
import '../../students/services/student_list.dart';
import '../models/attendance.dart';
import '../providers/attendance_providers.dart';
import '../services/attendance_repository.dart';
import '../services/attendance_stats.dart';
import '../widgets/status_selector.dart';
import '../widgets/status_style.dart';

/// Appel d'une classe pour une date et une séance.
///
/// Tous les élèves sont « présents » au départ : l'enseignant signale les
/// exceptions. Rien n'est écrit dans la base avant « Enregistrer ».
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({this.classroomId, this.date, this.session, super.key});

  final int? classroomId;
  final DateTime? date;
  final int? session;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  int? _classroomId;
  late DateTime _date;
  late int _session;
  final _status = <int, AttendanceStatus>{};
  final _reason = <int, String>{};
  bool _loading = false;
  bool _loadFailed = false;
  bool _existing = false;
  bool _dirty = false;
  bool _saving = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _classroomId = widget.classroomId;
    _date = dateOnly(widget.date ?? DateTime.now());
    _session = widget.session ?? 1;
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final id = _classroomId;
    if (id == null) return;
    final token = ++_loadToken;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final records = await ref
          .read(attendanceControllerProvider)
          .existingCall(id, _date, _session);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _status
          ..clear()
          ..addAll({for (final r in records) r.studentId: r.status});
        _reason
          ..clear()
          ..addAll({
            for (final r in records)
              if (r.reason != null) r.studentId: r.reason!,
          });
        _existing = records.isNotEmpty;
        _dirty = false;
        _loading = false;
      });
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted && token == _loadToken) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  /// Applique un changement de classe, de date ou de séance, après avoir
  /// demandé confirmation s'il y a des modifications non enregistrées.
  Future<void> _change(VoidCallback apply) async {
    if (_dirty) {
      final ok = await confirmAction(
        context,
        title: 'Abandonner les modifications ?',
        message: 'L’appel en cours n’a pas été enregistré.',
        confirmLabel: 'Abandonner',
      );
      if (!ok || !mounted) return;
    }
    setState(apply);
    await _load();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(today.year - 3),
      lastDate: today,
      helpText: 'Date de l’appel',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked != null && dateOnly(picked) != _date) {
      await _change(() => _date = dateOnly(picked));
    }
  }

  void _setStatus(Student student, AttendanceStatus status) {
    setState(() {
      _status[student.id] = status;
      if (status == AttendanceStatus.present) _reason.remove(student.id);
      _dirty = true;
    });
  }

  AttendanceStatus _statusOf(Student student) =>
      _status[student.id] ?? AttendanceStatus.present;

  AttendanceSummary _summary(List<Student> students) =>
      AttendanceSummary.ofStatuses(students.map(_statusOf));

  Future<void> _save(List<Student> students) async {
    final id = _classroomId;
    if (id == null || _saving || students.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(attendanceControllerProvider);
    final summary = _summary(students);
    final entries = [
      for (final s in students)
        AttendanceEntry(
          studentId: s.id,
          status: _statusOf(s),
          reason: _reason[s.id],
        ),
    ];
    setState(() => _saving = true);
    final ok = await guarded(
      messenger,
      () => controller.saveCall(
        classroomId: id,
        date: _date,
        session: _session,
        entries: entries,
      ),
      success:
          'Appel enregistré : ${summary.attended} présent'
          '${summary.attended > 1 ? 's' : ''}, ${summary.absences} absent'
          '${summary.absences > 1 ? 's' : ''}.',
      failure: 'L’appel n’a pas pu être enregistré. Réessayez.',
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _dirty = false;
        _existing = true;
      }
    });
    if (ok && router.canPop()) router.pop();
  }

  Future<void> _deleteCall() async {
    final id = _classroomId;
    if (id == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(attendanceControllerProvider);
    final confirmed = await confirmAction(
      context,
      title: 'Supprimer cet appel ?',
      message:
          'L’appel du ${formatLongDate(_date)} (séance $_session) sera '
          'supprimé pour toute la classe.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    final ok = await guarded(
      messenger,
      () => controller.deleteCall(id, _date, _session),
      success: 'Appel supprimé.',
    );
    if (ok && mounted) await _load();
  }

  Future<void> _confirmLeave() async {
    final router = GoRouter.of(context);
    final leave = await confirmAction(
      context,
      title: 'Quitter sans enregistrer ?',
      message: 'L’appel en cours n’a pas été enregistré.',
      confirmLabel: 'Quitter',
    );
    if (leave) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    final students = ref.watch(studentsProvider);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Faire l’appel'),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Plus d’actions',
              onSelected: (value) {
                if (value == 'all-present') {
                  setState(() {
                    _status.clear();
                    _reason.clear();
                    _dirty = true;
                  });
                } else {
                  _deleteCall();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'all-present',
                  child: Text('Tout le monde présent'),
                ),
                if (_existing)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Supprimer cet appel'),
                  ),
              ],
            ),
          ],
        ),
        body: classrooms.view(
          onRetry: () => ref.invalidate(classroomsProvider),
          data: (classes) => students.view(
            onRetry: () => ref.invalidate(studentsProvider),
            data: (all) => _content(classes, all),
          ),
        ),
      ),
    );
  }

  Widget _content(List<Classroom> classes, List<Student> all) {
    if (classes.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.class_outlined,
          title: 'Aucune classe',
          message: 'Créez une classe et ajoutez des élèves pour faire l’appel.',
          action: FilledButton.icon(
            onPressed: () => context.push(Routes.newClassroom),
            icon: const Icon(Icons.add),
            label: const Text('Créer une classe'),
          ),
        ),
      );
    }
    if (_classroomId == null && classes.length == 1) {
      final only = classes.single.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _classroomId == null) {
          setState(() => _classroomId = only);
          _load();
        }
      });
    }
    final classroomId = classes.any((c) => c.id == _classroomId)
        ? _classroomId
        : null;
    final roster = classroomId == null
        ? <Student>[]
        : filterStudents(all, classroomId: classroomId);
    final today = dateOnly(DateTime.now());

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                children: [
                  if (widget.classroomId == null)
                    DropdownButtonFormField<int>(
                      key: const Key('call-classroom'),
                      initialValue: classroomId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Classe'),
                      items: [
                        for (final c in classes)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text('${c.name} (${c.schoolYear})'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null && value != _classroomId) {
                          _change(() => _classroomId = value);
                        }
                      },
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        classes
                                .where((c) => c.id == classroomId)
                                .firstOrNull
                                ?.name ??
                            'Classe introuvable',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const Key('call-date'),
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                              suffixIcon: Icon(Icons.calendar_month_outlined),
                            ),
                            child: Text(
                              _date == today
                                  ? 'Aujourd’hui, ${formatLongDate(_date)}'
                                  : formatLongDate(_date),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 120,
                        child: DropdownButtonFormField<int>(
                          key: const Key('call-session'),
                          initialValue: _session,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Séance',
                          ),
                          items: [
                            for (
                              var n = 1;
                              n <= AttendanceRepository.maxSession;
                              n++
                            )
                              DropdownMenuItem(value: n, child: Text('$n')),
                          ],
                          onChanged: (value) {
                            if (value != null && value != _session) {
                              _change(() => _session = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_existing)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'Un appel existe déjà pour cette date et cette séance : '
                  'l’enregistrer le met à jour.',
                ),
              ),
            Expanded(child: _roster(classroomId, roster)),
            if (classroomId != null && roster.isNotEmpty && !_loading)
              _bottomBar(roster),
          ],
        ),
      ),
    );
  }

  Widget _roster(int? classroomId, List<Student> roster) {
    if (classroomId == null) {
      return const Center(
        child: EmptyState(
          icon: Icons.fact_check_outlined,
          title: 'Choisissez une classe',
          message: 'La liste des élèves s’affichera ici.',
        ),
      );
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadFailed) {
      return Center(
        child: EmptyState(
          icon: Icons.error_outline,
          title: 'Lecture impossible',
          message: 'L’appel n’a pas pu être lu. Rien n’a été modifié.',
          action: FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ),
      );
    }
    if (roster.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.person_add_alt_1,
            title: 'Aucun élève dans cette classe',
            message: 'Ajoutez des élèves pour pouvoir faire l’appel.',
            action: FilledButton.icon(
              onPressed: () => context.push(Routes.newStudentIn(classroomId)),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Ajouter un élève'),
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: roster.length + 1,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            'P présent • A absent • R retard • J absence justifiée. '
            'Tous les élèves sont présents au départ.',
            style: Theme.of(context).textTheme.bodySmall,
          );
        }
        final student = roster[index - 1];
        final status = _statusOf(student);
        return Card(
          key: ValueKey('call-row-${student.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StudentAvatar(student: student, radius: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        student.fullName,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                StatusSelector(
                  studentId: student.id,
                  value: status,
                  onChanged: (value) => _setStatus(student, value),
                ),
                if (status != AttendanceStatus.present)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextFormField(
                      key: Key('reason-${student.id}'),
                      initialValue: _reason[student.id],
                      maxLength: AttendanceRepository.maxReasonLength,
                      buildCounter:
                          (
                            context, {
                            required currentLength,
                            required isFocused,
                            maxLength,
                          }) => null,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Motif (facultatif)',
                        isDense: true,
                      ),
                      onChanged: (value) {
                        _reason[student.id] = value;
                        if (!_dirty) setState(() => _dirty = true);
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bottomBar(List<Student> roster) {
    final summary = _summary(roster);
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12,
                  children: [
                    for (final (status, count) in [
                      (AttendanceStatus.present, summary.present),
                      (AttendanceStatus.absent, summary.absent),
                      (AttendanceStatus.late, summary.late),
                      (AttendanceStatus.excused, summary.excused),
                    ])
                      Text(
                        '${status.letter} $count',
                        key: Key('count-${status.code}'),
                        style: TextStyle(
                          color: status.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const Key('call-save'),
                onPressed: _saving ? null : () => _save(roster),
                icon: const Icon(Icons.check),
                label: Text(_existing ? 'Mettre à jour' : 'Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
