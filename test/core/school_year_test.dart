import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/school_year.dart';

void main() {
  test('l’année scolaire change au mois d’août', () {
    expect(schoolYearFor(DateTime(2026, 7, 31)), '2025-2026');
    expect(schoolYearFor(DateTime(2026, 8, 1)), '2026-2027');
    expect(schoolYearFor(DateTime(2027, 1, 15)), '2026-2027');
  });

  test('seules les années consécutives sont acceptées', () {
    expect(isValidSchoolYear('2026-2027'), isTrue);
    expect(isValidSchoolYear('2026-2028'), isFalse);
    expect(isValidSchoolYear('26-27'), isFalse);
    expect(isValidSchoolYear(''), isFalse);
  });

  test('la liste proposée conserve les années déjà utilisées', () {
    final years = schoolYearChoices(
      DateTime(2026, 12, 8),
      extra: ['2020-2021', 'invalide'],
    );
    expect(years, [
      '2027-2028',
      '2026-2027',
      '2025-2026',
      '2024-2025',
      '2020-2021',
    ]);
  });
}
