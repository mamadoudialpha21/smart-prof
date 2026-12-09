import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/dates.dart';
import 'package:smart_prof/core/utilities/text_utils.dart';

void main() {
  test('dates ISO : lecture stricte', () {
    expect(isoDate(DateTime(2026, 3, 5)), '2026-03-05');
    expect(tryParseIsoDate('2026-03-05'), DateTime(2026, 3, 5));
    expect(tryParseIsoDate('2026-02-30'), isNull);
    expect(tryParseIsoDate('05/03/2026'), isNull);
    expect(tryParseIsoDate(null), isNull);
  });

  test('âge en années complètes', () {
    final today = DateTime(2026, 12, 9);
    expect(ageOn(DateTime(2012, 12, 9), today), 14);
    expect(ageOn(DateTime(2012, 12, 10), today), 13);
    expect(ageOn(DateTime(2012, 1, 1), today), 14);
  });

  test('dates en français', () {
    expect(formatLongDate(DateTime(2026, 12, 8)), 'mardi 8 décembre 2026');
    expect(formatMonthYear(2027, 2), 'Février 2027');
  });

  test('majuscules des noms et initiales', () {
    expect(titleCase('  mamadou   alpha '), 'Mamadou Alpha');
    expect(titleCase("jean-pierre d'ÉTÉ"), "Jean-Pierre D'Été");
    expect(initialsOf('Mamadou Alpha Diallo'), 'MD');
    expect(initialsOf('  '), '?');
    expect(formatPercent(87.456), '87,5 %');
    expect(formatPercent(null), '—');
  });
}
