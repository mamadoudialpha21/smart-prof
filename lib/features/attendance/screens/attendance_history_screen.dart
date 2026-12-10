import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../students/models/student.dart';
import '../../students/providers/student_providers.dart';
import '../models/attendance.dart';
import '../providers/attendance_providers.dart';
import '../services/attendance_history.dart';
import '../widgets/status_style.dart';

enum _Period { last30, trimester, year, all }

enum _Show { all, absences, lates }

/// Historique des appels, avec filtres par classe, élève et période.
class AttendanceHistoryScreen extends ConsumerStatefulWidget {
  const AttendanceHistoryScreen({this.classroomId, this.studentId, super.key});

  final int? classroomId;
  final int? studentId;

  @override
  ConsumerState<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState
    extends ConsumerState<AttendanceHistoryScreen> {
  int? _classroomId;
  _Period _period = _Period.last30;
  _Show _show = _Show.all;

  @override
  void initState() {
    super.initState();
    _classroomId = widget.classroomId;
  }

  AttendanceFilter _filter(DateTime today) {
    final settings = ref.read(settingsProvider);
    final periods = settings.periods(settings.schoolYear(today));
    return AttendanceFilter(
      classroomId: _classroomId,
      studentId: widget.studentId,
      from: switch (_period) {
        _Period.last30 => today.subtract(const Duration(days: 29)),
        _Period.trimester =>
          periods.trimesterOf(today) == null
              ? periods.year.start
              : periods.trimester(periods.trimesterOf(today)!).start,
        _Period.year => periods.year.start,
        _Period.all => null,
      },
      to: today,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final classrooms = ref.watch(classroomsProvider);
    final students = ref.watch(studentsProvider);
    final records = ref.watch(attendanceProvider(_filter(today)));
    final studentId = widget.studentId;
    final student = studentId == null
        ? null
        : students.value?.where((s) => s.id == studentId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          student == null
              ? 'Historique des présences'
              : 'Présences • ${student.fullName}',
        ),
      ),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: (classes) => students.view(
          onRetry: () => ref.invalidate(studentsProvider),
          data: (allStudents) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  _filters(classes),
                  Expanded(
                    child: records.view(
                      onRetry: () => ref.invalidate(attendanceProvider),
                      data: (list) => _list(list, classes, allStudents),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters(List<Classroom> classes) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.studentId == null && classes.length > 1)
            DropdownButtonFormField<int?>(
              key: const Key('history-class'),
              initialValue: classes.any((c) => c.id == _classroomId)
                  ? _classroomId
                  : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Classe'),
              items: [
                const DropdownMenuItem<int?>(child: Text('Toutes les classes')),
                for (final c in classes)
                  DropdownMenuItem<int?>(
                    value: c.id,
                    child: Text('${c.name} (${c.schoolYear})'),
                  ),
              ],
              onChanged: (value) => setState(() => _classroomId = value),
            ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (period, label) in const [
                  (_Period.last30, '30 jours'),
                  (_Period.trimester, 'Ce trimestre'),
                  (_Period.year, 'Année scolaire'),
                  (_Period.all, 'Tout'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _period == period,
                      onSelected: (_) => setState(() => _period = period),
                    ),
                  ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (show, label) in const [
                  (_Show.all, 'Tout afficher'),
                  (_Show.absences, 'Absences'),
                  (_Show.lates, 'Retards'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _show == show,
                      onSelected: (_) => setState(() => _show = show),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _matches(AttendanceStatus status) => switch (_show) {
    _Show.all => true,
    _Show.absences => status.isAbsence,
    _Show.lates => status == AttendanceStatus.late,
  };

  Widget _list(
    List<AttendanceRecord> records,
    List<Classroom> classes,
    List<Student> students,
  ) {
    final classNames = {for (final c in classes) c.id: c.name};
    final names = {for (final s in students) s.id: s.fullName};

    if (widget.studentId != null) {
      final rows = records.where((r) => _matches(r.status)).toList()
        ..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : b.session.compareTo(a.session);
        });
      if (rows.isEmpty) return _empty();
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: rows.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final r = rows[index];
          return Card(
            child: ListTile(
              leading: Icon(r.status.icon, color: r.status.color),
              title: Text('${r.status.label} • ${formatLongDate(r.date)}'),
              subtitle: Text(
                [
                  classNames[r.classroomId] ?? 'Classe supprimée',
                  'Séance ${r.session}',
                  if (r.reason != null) r.reason!,
                ].join(' • '),
              ),
              onTap: () => context.push(
                Routes.callFor(
                  classroomId: r.classroomId,
                  isoDay: isoDate(r.date),
                  session: r.session,
                ),
              ),
            ),
          );
        },
      );
    }

    final groups = groupCalls(records)
        .where(
          (g) => switch (_show) {
            _Show.all => true,
            _Show.absences => g.summary.absences > 0,
            _Show.lates => g.summary.late > 0,
          },
        )
        .toList();
    if (groups.isEmpty) return _empty();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: groups.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final g = groups[index];
        final summary = g.summary;
        final exceptions = g.exceptions;
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push(
              Routes.callFor(
                classroomId: g.classroomId,
                isoDay: isoDate(g.date),
                session: g.session,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatLongDate(g.date),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${classNames[g.classroomId] ?? 'Classe supprimée'} • '
                    'Séance ${g.session} • '
                    '${summary.present + summary.late}/${summary.total} présents',
                  ),
                  const SizedBox(height: 8),
                  if (exceptions.isEmpty)
                    const Text('Tous les élèves étaient présents.')
                  else
                    for (final r in exceptions)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              r.status.icon,
                              size: 18,
                              color: r.status.color,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${names[r.studentId] ?? 'Élève supprimé'}'
                                ' — ${r.status.label}'
                                '${r.reason == null ? '' : ' (${r.reason})'}',
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _empty() => const Center(
    child: SingleChildScrollView(
      child: EmptyState(
        icon: Icons.history,
        title: 'Aucune présence',
        message: 'Aucun appel ne correspond à ces filtres.',
      ),
    ),
  );
}
