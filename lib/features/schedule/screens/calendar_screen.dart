import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/dates.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../models/calendar_event.dart';
import '../models/lesson.dart';
import '../providers/schedule_providers.dart';
import '../services/agenda.dart';

/// Calendrier du mois : les événements en points, et l'agenda du jour choisi
/// (cours de la semaine type et événements).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({this.initialDay, super.key});

  final DateTime? initialDay;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _selected;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _selected = dateOnly(widget.initialDay ?? DateTime.now());
    _month = DateTime(_selected.year, _selected.month);
  }

  void _goToMonth(int delta) => setState(() {
    _month = DateTime(_month.year, _month.month + delta);
    _selected = DateTime(_month.year, _month.month);
  });

  void _goToToday() {
    final today = dateOnly(DateTime.now());
    setState(() {
      _selected = today;
      _month = DateTime(today.year, today.month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lessons = ref.watch(lessonsProvider);
    final events = ref.watch(eventsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendrier et événements'),
        actions: [
          IconButton(
            key: const Key('calendar-timetable'),
            tooltip: 'Emploi du temps',
            icon: const Icon(Icons.schedule),
            onPressed: () => context.push(Routes.timetable),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('event-add'),
        onPressed: () =>
            context.push(Routes.newEventOn(isoDay: isoDate(_selected))),
        icon: const Icon(Icons.add),
        label: const Text('Nouvel événement'),
      ),
      body: lessons.view(
        onRetry: () => ref.invalidate(lessonsProvider),
        data: (allLessons) => events.view(
          onRetry: () => ref.invalidate(eventsProvider),
          data: (allEvents) => _content(context, allLessons, allEvents),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Lesson> lessons,
    List<CalendarEvent> events,
  ) {
    final names = {
      for (final c
          in ref.watch(classroomsProvider).value ?? const <Classroom>[])
        c.id: c.name,
    };
    final agenda = buildDayAgenda(
      _selected,
      lessons: lessons,
      events: events,
      classNames: names,
    );
    final theme = Theme.of(context);
    final today = dateOnly(DateTime.now());
    final cells = monthCells(_month.year, _month.month);

    bool hasEvent(DateTime day) => events.any((e) => e.occursOn(day));

    return PageBody(
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('calendar-prev'),
              tooltip: 'Mois précédent',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _goToMonth(-1),
            ),
            Expanded(
              child: Text(
                formatMonthYear(_month.year, _month.month),
                key: const Key('calendar-month'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            ),
            IconButton(
              key: const Key('calendar-next'),
              tooltip: 'Mois suivant',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _goToMonth(1),
            ),
            TextButton(
              key: const Key('calendar-today'),
              onPressed: _goToToday,
              child: const Text('Aujourd’hui'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final initial in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Center(
                  child: Text(initial, style: theme.textTheme.labelLarge),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < cells.length ~/ 7; row++)
          Row(
            children: [
              for (final day in cells.sublist(row * 7, row * 7 + 7))
                Expanded(
                  child: day == null
                      ? const SizedBox(height: 48)
                      : _DayCell(
                          day: day,
                          selected: day == _selected,
                          isToday: day == today,
                          hasEvent: hasEvent(day),
                          onTap: () => setState(() => _selected = day),
                        ),
                ),
            ],
          ),
        const SizedBox(height: 16),
        Text(
          capitalizeFirst(formatLongDate(_selected)),
          key: const Key('agenda-title'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (agenda.isEmpty)
          Text(
            'Rien de prévu ce jour.',
            key: const Key('agenda-empty'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          )
        else
          for (final item in agenda) _AgendaCard(item: item),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.hasEvent,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool isToday;
  final bool hasEvent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label:
          '${formatLongDate(day)}${hasEvent ? ', avec événement' : ''}'
          '${isToday ? ', aujourd’hui' : ''}',
      button: true,
      selected: selected,
      child: InkWell(
        key: Key('day-${isoDate(day)}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primary : null,
                border: isToday && !selected
                    ? Border.all(color: scheme.primary)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      color: selected ? scheme.onPrimary : null,
                      fontWeight: isToday ? FontWeight.bold : null,
                    ),
                  ),
                  SizedBox(
                    height: 6,
                    child: hasEvent
                        ? Icon(
                            Icons.circle,
                            key: Key('event-dot-${isoDate(day)}'),
                            size: 5,
                            color: selected
                                ? scheme.onPrimary
                                : scheme.tertiary,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgendaCard extends StatelessWidget {
  const _AgendaCard({required this.item});

  final AgendaItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = item.lesson;
    final event = item.event;
    final key = lesson != null
        ? Key('agenda-lesson-${lesson.id}')
        : Key('agenda-event-${event!.id}');
    return Card(
      child: ListTile(
        key: key,
        isThreeLine: item.conflicts.isNotEmpty,
        leading: Icon(
          lesson != null ? Icons.school_outlined : Icons.event_outlined,
        ),
        title: Text(
          item.allDay
              ? '${item.title} (toute la journée)'
              : '${formatTimeRange(item.startMinutes!, item.endMinutes!)}  '
                    '${item.title}',
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.subtitle),
            for (final conflict in item.conflicts)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        conflict,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(
          lesson != null
              ? Routes.editLesson(lesson.id)
              : Routes.editEvent(event!.id),
        ),
      ),
    );
  }
}
