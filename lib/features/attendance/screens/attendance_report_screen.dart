import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../students/providers/student_providers.dart';
import '../models/attendance.dart';
import '../providers/attendance_providers.dart';
import '../services/attendance_report.dart';
import '../widgets/status_style.dart';

enum _Kind { month, trimester, year }

/// Rapport de présence d'une classe : mensuel, trimestriel ou annuel.
class AttendanceReportScreen extends ConsumerStatefulWidget {
  const AttendanceReportScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  ConsumerState<AttendanceReportScreen> createState() =>
      _AttendanceReportScreenState();
}

class _AttendanceReportScreenState
    extends ConsumerState<AttendanceReportScreen> {
  static const _absenceAlert = 3;

  int? _classroomId;
  _Kind _kind = _Kind.month;
  DateTime? _month;
  int? _trimester;

  @override
  void initState() {
    super.initState();
    _classroomId = widget.classroomId;
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Rapport de présences')),
      body: classrooms.view(
        onRetry: () => ref.invalidate(classroomsProvider),
        data: _content,
      ),
    );
  }

  Widget _content(List<Classroom> classes) {
    if (classes.isEmpty) {
      return const Center(
        child: EmptyState(
          icon: Icons.class_outlined,
          title: 'Aucune classe',
          message: 'Créez une classe pour obtenir un rapport.',
        ),
      );
    }
    final classroom =
        classes.where((c) => c.id == _classroomId).firstOrNull ??
        (classes.length == 1 ? classes.single : null);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            DropdownButtonFormField<int>(
              key: const Key('report-class'),
              initialValue: classroom?.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Classe'),
              items: [
                for (final c in classes)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text('${c.name} (${c.schoolYear})'),
                  ),
              ],
              onChanged: (value) => setState(() {
                _classroomId = value;
                _month = null;
                _trimester = null;
              }),
            ),
            if (classroom == null)
              const EmptyState(
                icon: Icons.fact_check_outlined,
                title: 'Choisissez une classe',
                message: 'Le rapport s’affichera ici.',
              )
            else
              ..._report(classroom),
          ],
        ),
      ),
    );
  }

  List<Widget> _report(Classroom classroom) {
    final settings = ref.watch(settingsProvider);
    final periods = settings.periods(classroom.schoolYear);
    final months = monthsOfSchoolYear(periods);
    final today = dateOnly(DateTime.now());
    final month =
        months.where((m) => m == _month).firstOrNull ??
        months
            .where((m) => m.year == today.year && m.month == today.month)
            .firstOrNull ??
        months.first;
    final trimester = _trimester ?? periods.trimesterOf(today) ?? 1;
    final range = switch (_kind) {
      _Kind.month => monthRange(month),
      _Kind.trimester => periods.trimester(trimester),
      _Kind.year => periods.year,
    };

    final records = ref.watch(
      attendanceProvider(
        AttendanceFilter(
          classroomId: classroom.id,
          from: range.start,
          to: range.end,
        ),
      ),
    );
    final students = ref.watch(studentsProvider);

    return [
      const SizedBox(height: 12),
      SegmentedButton<_Kind>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: _Kind.month, label: Text('Mois')),
          ButtonSegment(value: _Kind.trimester, label: Text('Trimestre')),
          ButtonSegment(value: _Kind.year, label: Text('Année')),
        ],
        selected: {_kind},
        onSelectionChanged: (value) => setState(() => _kind = value.first),
      ),
      const SizedBox(height: 12),
      switch (_kind) {
        _Kind.month => DropdownButtonFormField<DateTime>(
          key: const Key('report-month'),
          initialValue: month,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Mois'),
          items: [
            for (final m in months)
              DropdownMenuItem(
                value: m,
                child: Text(formatMonthYear(m.year, m.month)),
              ),
          ],
          onChanged: (value) => setState(() => _month = value),
        ),
        _Kind.trimester => Wrap(
          spacing: 8,
          children: [
            for (var n = 1; n <= 3; n++)
              ChoiceChip(
                label: Text('Trimestre $n'),
                selected: trimester == n,
                onSelected: (_) => setState(() => _trimester = n),
              ),
          ],
        ),
        _Kind.year => Text('Année scolaire ${classroom.schoolYear}'),
      },
      const SizedBox(height: 4),
      Text(
        'Du ${formatDate(range.start)} au ${formatDate(range.end)}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      records.view(
        onRetry: () => ref.invalidate(attendanceProvider),
        data: (list) => students.view(
          onRetry: () => ref.invalidate(studentsProvider),
          data: (all) => _body(
            buildAttendanceReport(
              classroom: classroom,
              range: range,
              students: all,
              records: list,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _body(AttendanceReport report) {
    final theme = Theme.of(context);
    final total = report.total;
    if (report.callCount == 0) {
      return const Card(
        child: EmptyState(
          icon: Icons.event_busy_outlined,
          title: 'Aucun appel sur cette période',
          message: 'Faites l’appel pour voir apparaître le rapport.',
        ),
      );
    }
    final frequent = report.frequentAbsentees(minAbsences: _absenceAlert);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Taux de présence : ${formatPercent(total.rate)}',
                  key: const Key('report-rate'),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${report.callCount} appel${report.callCount > 1 ? 's' : ''}'
                  ' • ${total.present} présences • ${total.late} retards • '
                  '${total.absent} absences • ${total.excused} justifiées',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Élèves souvent absents',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (frequent.isEmpty)
                  const Text(
                    'Aucun élève n’a $_absenceAlert absences ou plus sur '
                    'cette période.',
                  )
                else
                  for (final row in frequent)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            AttendanceStatus.absent.icon,
                            size: 18,
                            color: AttendanceStatus.absent.color,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(row.student.fullName)),
                          Text(
                            '${row.summary.absences} absence'
                            '${row.summary.absences > 1 ? 's' : ''}',
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 20,
              columns: const [
                DataColumn(label: Text('Élève')),
                DataColumn(label: Text('P'), numeric: true),
                DataColumn(label: Text('A'), numeric: true),
                DataColumn(label: Text('R'), numeric: true),
                DataColumn(label: Text('J'), numeric: true),
                DataColumn(label: Text('Taux'), numeric: true),
              ],
              rows: [
                for (final row in report.rows)
                  DataRow(
                    cells: [
                      DataCell(Text(row.student.fullName)),
                      DataCell(Text('${row.summary.present}')),
                      DataCell(Text('${row.summary.absent}')),
                      DataCell(Text('${row.summary.late}')),
                      DataCell(Text('${row.summary.excused}')),
                      DataCell(Text(formatPercent(row.summary.rate))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'P présent • A absent • R retard • J absence justifiée. Le taux '
          'compte les retards comme des présences.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
