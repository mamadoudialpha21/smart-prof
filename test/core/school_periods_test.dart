import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/dates.dart';
import 'package:smart_prof/core/utilities/school_periods.dart';

void main() {
  test('trimestres par défaut : septembre, janvier, avril', () {
    final periods = SchoolPeriods('2026-2027');
    expect(
      periods.trimester(1),
      DateRange(DateTime(2026, 9, 1), DateTime(2026, 12, 31)),
    );
    expect(
      periods.trimester(2),
      DateRange(DateTime(2027, 1, 1), DateTime(2027, 3, 31)),
    );
    expect(
      periods.trimester(3),
      DateRange(DateTime(2027, 4, 1), DateTime(2027, 8, 31)),
    );
    expect(
      periods.year,
      DateRange(DateTime(2026, 9, 1), DateTime(2027, 8, 31)),
    );
  });

  test('un mois de début personnalisé (octobre, janvier, avril)', () {
    final periods = SchoolPeriods('2026-2027', startMonths: [10, 1, 4]);
    expect(periods.trimester(1).start, DateTime(2026, 10, 1));
    expect(periods.trimester(1).end, DateTime(2026, 12, 31));
    expect(periods.trimester(3).end, DateTime(2027, 9, 30));
  });

  test('les trimestres couvrent l’année sans trou ni chevauchement', () {
    final periods = SchoolPeriods('2026-2027', startMonths: [10, 2, 5]);
    for (
      var day = periods.year.start;
      !day.isAfter(periods.year.end);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final owners = [
        for (var n = 1; n <= 3; n++)
          if (periods.trimester(n).contains(day)) n,
      ];
      expect(owners.length, 1, reason: isoDate(day));
    }
  });

  test('trimesterOf', () {
    final periods = SchoolPeriods('2026-2027');
    expect(periods.trimesterOf(DateTime(2026, 12, 9)), 1);
    expect(periods.trimesterOf(DateTime(2027, 3, 31)), 2);
    expect(periods.trimesterOf(DateTime(2027, 4, 1)), 3);
    expect(periods.trimesterOf(DateTime(2026, 8, 31)), isNull);
  });

  test('refuse des mois dans le désordre ou répétés', () {
    expect(SchoolPeriods.validate([9, 1, 4]), isNull);
    expect(SchoolPeriods.validate([9, 9, 4]), isNotNull);
    expect(SchoolPeriods.validate([9, 4, 1]), isNotNull);
    expect(SchoolPeriods.validate([9, 1]), isNotNull);
    expect(SchoolPeriods.validate([0, 1, 4]), isNotNull);
    expect(
      () => SchoolPeriods('2026-2027', startMonths: [9, 4, 1]),
      throwsA(anything),
    );
  });
}
