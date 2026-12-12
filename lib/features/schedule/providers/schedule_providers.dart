import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_revision.dart';
import '../../../core/database/database_provider.dart';
import '../models/calendar_event.dart';
import '../models/lesson.dart';
import '../services/event_repository.dart';
import '../services/lesson_repository.dart';

final lessonRepositoryProvider = Provider<LessonRepository>(
  (ref) => LessonRepository(ref.watch(databaseProvider)),
);

final eventRepositoryProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(databaseProvider)),
);

/// Cours de toutes les classes. Relus après chaque modification.
final lessonsProvider = FutureProvider<List<Lesson>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(lessonRepositoryProvider).fetchAll();
});

final eventsProvider = FutureProvider<List<CalendarEvent>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(eventRepositoryProvider).fetchAll();
});

final scheduleControllerProvider = Provider<ScheduleController>(
  ScheduleController.new,
);

/// Modifications de l'emploi du temps et du calendrier : écrit dans SQLite,
/// puis prévient les écrans.
class ScheduleController {
  ScheduleController(this._ref);

  final Ref _ref;

  LessonRepository get _lessons => _ref.read(lessonRepositoryProvider);
  EventRepository get _events => _ref.read(eventRepositoryProvider);

  void _changed() => _ref.read(dataRevisionProvider.notifier).bump();

  Future<Lesson> createLesson(LessonDraft draft) async {
    final lesson = await _lessons.create(draft);
    _changed();
    return lesson;
  }

  Future<Lesson> updateLesson(int id, LessonDraft draft) async {
    final lesson = await _lessons.update(id, draft);
    _changed();
    return lesson;
  }

  Future<void> deleteLesson(int id) async {
    await _lessons.delete(id);
    _changed();
  }

  Future<CalendarEvent> createEvent(EventDraft draft) async {
    final event = await _events.create(draft);
    _changed();
    return event;
  }

  Future<CalendarEvent> updateEvent(int id, EventDraft draft) async {
    final event = await _events.update(id, draft);
    _changed();
    return event;
  }

  Future<void> deleteEvent(int id) async {
    await _events.delete(id);
    _changed();
  }
}
