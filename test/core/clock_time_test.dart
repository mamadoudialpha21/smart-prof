import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/clock_time.dart';

void main() {
  test('formatMinutes écrit les heures sur deux chiffres', () {
    expect(formatMinutes(0), '00:00');
    expect(formatMinutes(510), '08:30');
    expect(formatMinutes(13 * 60 + 5), '13:05');
    expect(formatMinutes(minutesPerDay), '24:00');
  });

  test('formatTimeRange', () {
    expect(formatTimeRange(480, 570), '08:00 – 09:30');
  });

  test('formatDuration', () {
    expect(formatDuration(45), '45 min');
    expect(formatDuration(60), '1 h');
    expect(formatDuration(90), '1 h 30');
    expect(formatDuration(125), '2 h 05');
  });

  test(
    'minutesOverlap : deux plages qui se touchent ne se chevauchent pas',
    () {
      expect(minutesOverlap(480, 540, 540, 600), isFalse);
      expect(minutesOverlap(540, 600, 480, 540), isFalse);
      expect(minutesOverlap(480, 541, 540, 600), isTrue);
      expect(minutesOverlap(480, 600, 500, 520), isTrue);
      expect(minutesOverlap(500, 520, 480, 600), isTrue);
      expect(minutesOverlap(480, 500, 520, 540), isFalse);
    },
  );
}
