import 'package:smart_prof/core/utilities/app_exception.dart';
import 'package:smart_prof/core/utilities/clock_time.dart';
import 'package:smart_prof/features/classrooms/services/classroom_repository.dart';
import 'package:smart_prof/features/schedule/models/calendar_event.dart';
import 'package:smart_prof/features/schedule/models/lesson.dart';
import 'package:smart_prof/features/schedule/services/event_repository.dart';
import 'package:smart_prof/features/schedule/services/lesson_repository.dart';
import 'package:smart_prof/features/schedule/services/schedule_validator.dart';

/// Faux dépôts de l'emploi du temps pour les tests d'interface uniquement :
/// les vrais dépôts sont testés sur SQLite (lesson_repository_test.dart et
/// event_repository_test.dart).
class InMemoryScheduleData {
  InMemoryScheduleData(this._classrooms);

  final ClassroomRepository _classrooms;
  final lessonRows = <int, Lesson>{};
  final eventRows = <int, CalendarEvent>{};
  var _nextId = 1;

  int nextId() => _nextId++;

  late final lessons = InMemoryLessonRepository(this);
  late final events = InMemoryEventRepository(this);

  Future<Lesson> addLesson(
    int classroomId,
    String title, {
    int weekday = 1,
    int start = 480,
    int end = 540,
    String? room,
  }) => lessons.create(
    LessonDraft(
      classroomId: classroomId,
      title: title,
      weekday: weekday,
      startMinutes: start,
      endMinutes: end,
      room: room,
    ),
  );

  Future<CalendarEvent> addEvent(
    String title,
    DateTime day, {
    EventCategory category = EventCategory.meeting,
    DateTime? end,
    int? from,
    int? to,
    int? classroomId,
  }) => events.create(
    EventDraft(
      title: title,
      category: category,
      startDate: day,
      endDate: end ?? day,
      startMinutes: from,
      endMinutes: to,
      classroomId: classroomId,
    ),
  );

  Future<String> classNameOf(int id) async {
    final classroom = (await _classrooms.fetchAll())
        .where((c) => c.id == id)
        .firstOrNull;
    if (classroom == null) {
      throw const AppException('Cette classe n’existe plus.');
    }
    return classroom.name;
  }
}

class InMemoryLessonRepository implements LessonRepository {
  InMemoryLessonRepository(this._data);

  final InMemoryScheduleData _data;
  final _now = DateTime(2026, 1, 1);

  @override
  Future<List<Lesson>> fetchAll() async =>
      _data.lessonRows.values.toList()..sort((a, b) {
        final byDay = a.weekday.compareTo(b.weekday);
        if (byDay != 0) return byDay;
        final byStart = a.startMinutes.compareTo(b.startMinutes);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });

  @override
  Future<Lesson?> find(int id) async => _data.lessonRows[id];

  @override
  Future<Lesson> create(LessonDraft draft) async {
    final clean = await _check(draft);
    final id = _data.nextId();
    return _data.lessonRows[id] = _build(id, clean);
  }

  @override
  Future<Lesson> update(int id, LessonDraft draft) async {
    if (!_data.lessonRows.containsKey(id)) {
      throw const AppException('Ce cours n’existe plus.');
    }
    final clean = await _check(draft, exceptId: id);
    return _data.lessonRows[id] = _build(id, clean);
  }

  @override
  Future<void> delete(int id) async {
    if (_data.lessonRows.remove(id) == null) {
      throw const AppException('Ce cours n’existe plus.');
    }
  }

  Lesson _build(int id, LessonDraft d) => Lesson(
    id: id,
    classroomId: d.classroomId,
    title: d.title,
    weekday: d.weekday,
    startMinutes: d.startMinutes,
    endMinutes: d.endMinutes,
    room: d.room,
    note: d.note,
    createdAt: _now,
    updatedAt: _now,
  );

  Future<LessonDraft> _check(LessonDraft draft, {int? exceptId}) async {
    final clean = draft.normalized();
    final error =
        ScheduleValidator.lessonTitle(clean.title) ??
        ScheduleValidator.weekday(clean.weekday) ??
        ScheduleValidator.lessonTimes(clean.startMinutes, clean.endMinutes) ??
        ScheduleValidator.room(clean.room) ??
        ScheduleValidator.note(clean.note);
    if (error != null) throw AppException(error);
    await _data.classNameOf(clean.classroomId);
    for (final other in _data.lessonRows.values) {
      if (other.id == exceptId || other.weekday != clean.weekday) continue;
      if (minutesOverlap(
        other.startMinutes,
        other.endMinutes,
        clean.startMinutes,
        clean.endMinutes,
      )) {
        throw AppException(
          lessonConflictMessage(
            title: other.title,
            className: await _data.classNameOf(other.classroomId),
            weekday: clean.weekday,
            startMinutes: other.startMinutes,
            endMinutes: other.endMinutes,
          ),
        );
      }
    }
    return clean;
  }
}

class InMemoryEventRepository implements EventRepository {
  InMemoryEventRepository(this._data);

  final InMemoryScheduleData _data;
  final _now = DateTime(2026, 1, 1);

  @override
  Future<List<CalendarEvent>> fetchAll() async =>
      _data.eventRows.values.toList()..sort((a, b) {
        final byDate = a.startDate.compareTo(b.startDate);
        if (byDate != 0) return byDate;
        final byStart = (a.startMinutes ?? -1).compareTo(b.startMinutes ?? -1);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });

  @override
  Future<CalendarEvent?> find(int id) async => _data.eventRows[id];

  @override
  Future<CalendarEvent> create(EventDraft draft) async {
    final clean = await _check(draft);
    final id = _data.nextId();
    return _data.eventRows[id] = _build(id, clean);
  }

  @override
  Future<CalendarEvent> update(int id, EventDraft draft) async {
    if (!_data.eventRows.containsKey(id)) {
      throw const AppException('Cet événement n’existe plus.');
    }
    final clean = await _check(draft);
    return _data.eventRows[id] = _build(id, clean);
  }

  @override
  Future<void> delete(int id) async {
    if (_data.eventRows.remove(id) == null) {
      throw const AppException('Cet événement n’existe plus.');
    }
  }

  CalendarEvent _build(int id, EventDraft d) => CalendarEvent(
    id: id,
    title: d.title,
    category: d.category,
    startDate: d.startDate,
    endDate: d.endDate,
    startMinutes: d.startMinutes,
    endMinutes: d.endMinutes,
    classroomId: d.classroomId,
    description: d.description,
    createdAt: _now,
    updatedAt: _now,
  );

  Future<EventDraft> _check(EventDraft draft) async {
    final clean = draft.normalized();
    final error =
        ScheduleValidator.eventTitle(clean.title) ??
        ScheduleValidator.eventDates(clean.startDate, clean.endDate) ??
        ScheduleValidator.eventTimes(
          startDate: clean.startDate,
          endDate: clean.endDate,
          start: clean.startMinutes,
          end: clean.endMinutes,
        ) ??
        ScheduleValidator.description(clean.description);
    if (error != null) throw AppException(error);
    final classroom = clean.classroomId;
    if (classroom != null) await _data.classNameOf(classroom);
    return clean;
  }
}
