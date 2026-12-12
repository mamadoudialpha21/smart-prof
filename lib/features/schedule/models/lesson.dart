import '../../../core/utilities/clock_time.dart';
import '../../../core/utilities/text_utils.dart';

/// Un cours de l'emploi du temps : il se répète chaque semaine, le même jour.
class Lesson {
  const Lesson({
    required this.id,
    required this.classroomId,
    required this.title,
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
    required this.createdAt,
    required this.updatedAt,
    this.room,
    this.note,
  });

  factory Lesson.fromRow(Map<String, Object?> row) => Lesson(
    id: row['id']! as int,
    classroomId: row['classroom_id']! as int,
    title: row['title']! as String,
    weekday: row['weekday']! as int,
    startMinutes: row['start_minutes']! as int,
    endMinutes: row['end_minutes']! as int,
    room: row['room'] as String?,
    note: row['note'] as String?,
    createdAt: DateTime.parse(row['created_at']! as String),
    updatedAt: DateTime.parse(row['updated_at']! as String),
  );

  final int id;
  final int classroomId;
  final String title;

  /// 1 = lundi ... 7 = dimanche, comme `DateTime.weekday`.
  final int weekday;
  final int startMinutes;
  final int endMinutes;
  final String? room;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  int get durationMinutes => endMinutes - startMinutes;

  bool overlaps(int start, int end) =>
      minutesOverlap(startMinutes, endMinutes, start, end);
}

class LessonDraft {
  const LessonDraft({
    required this.classroomId,
    required this.title,
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
    this.room,
    this.note,
  });

  final int classroomId;
  final String title;
  final int weekday;
  final int startMinutes;
  final int endMinutes;
  final String? room;
  final String? note;

  LessonDraft normalized() => LessonDraft(
    classroomId: classroomId,
    title: collapseSpaces(title),
    weekday: weekday,
    startMinutes: startMinutes,
    endMinutes: endMinutes,
    room: _optional(room),
    note: _optional(note),
  );
}

String? _optional(String? text) {
  final clean = collapseSpaces(text ?? '');
  return clean.isEmpty ? null : clean;
}
