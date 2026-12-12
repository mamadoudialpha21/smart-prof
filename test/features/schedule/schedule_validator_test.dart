import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/features/schedule/services/schedule_validator.dart';

void main() {
  group('cours', () {
    test('titre obligatoire et limité', () {
      expect(ScheduleValidator.lessonTitle(null), isNotNull);
      expect(ScheduleValidator.lessonTitle('   '), isNotNull);
      expect(ScheduleValidator.lessonTitle('Maths'), isNull);
      expect(ScheduleValidator.lessonTitle('a' * 61), isNotNull);
      expect(ScheduleValidator.lessonTitle('a' * 60), isNull);
    });

    test('jour de 1 à 7', () {
      expect(ScheduleValidator.weekday(null), isNotNull);
      expect(ScheduleValidator.weekday(0), isNotNull);
      expect(ScheduleValidator.weekday(8), isNotNull);
      expect(ScheduleValidator.weekday(1), isNull);
      expect(ScheduleValidator.weekday(7), isNull);
    });

    test('heures : fin après début, dans la journée', () {
      expect(ScheduleValidator.lessonTimes(480, 540), isNull);
      expect(ScheduleValidator.lessonTimes(480, 480), isNotNull);
      expect(ScheduleValidator.lessonTimes(540, 480), isNotNull);
      expect(ScheduleValidator.lessonTimes(-1, 60), isNotNull);
      expect(ScheduleValidator.lessonTimes(1440, 1500), isNotNull);
      expect(ScheduleValidator.lessonTimes(1380, 1440), isNull);
      expect(ScheduleValidator.lessonTimes(1380, 1441), isNotNull);
    });

    test('salle et note limitées', () {
      expect(ScheduleValidator.room(null), isNull);
      expect(ScheduleValidator.room('a' * 41), isNotNull);
      expect(ScheduleValidator.note('a' * 201), isNotNull);
      expect(ScheduleValidator.note('a' * 200), isNull);
    });
  });

  group('événements', () {
    test('titre et description', () {
      expect(ScheduleValidator.eventTitle(''), isNotNull);
      expect(ScheduleValidator.eventTitle('Réunion'), isNull);
      expect(ScheduleValidator.eventTitle('a' * 81), isNotNull);
      expect(ScheduleValidator.description('a' * 501), isNotNull);
      expect(ScheduleValidator.description(null), isNull);
    });

    test('dates : fin pas avant début, un an maximum', () {
      final d = DateTime(2026, 9, 7);
      expect(ScheduleValidator.eventDates(d, d), isNull);
      expect(ScheduleValidator.eventDates(d, DateTime(2026, 9, 6)), isNotNull);
      expect(ScheduleValidator.eventDates(d, DateTime(2026, 9, 20)), isNull);
      expect(
        ScheduleValidator.eventDates(d, d.add(const Duration(days: 365))),
        isNull,
      );
      expect(ScheduleValidator.eventDates(d, DateTime(2027, 9, 8)), isNotNull);
    });

    test('heures : les deux ou aucune, un seul jour', () {
      final d = DateTime(2026, 9, 7);
      String? times(DateTime end, [int? s, int? e]) =>
          ScheduleValidator.eventTimes(
            startDate: d,
            endDate: end,
            start: s,
            end: e,
          );
      expect(times(d), isNull);
      expect(times(d, 480, 540), isNull);
      expect(times(d, 480), isNotNull);
      expect(times(d, null, 540), isNotNull);
      expect(times(DateTime(2026, 9, 8), 480, 540), isNotNull);
      expect(times(d, 540, 480), isNotNull);
    });
  });
}
