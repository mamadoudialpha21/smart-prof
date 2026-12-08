import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/text_utils.dart';

void main() {
  test('la clé de recherche ignore accents, majuscules et espaces', () {
    expect(searchKey('  6ÈME   Année '), '6eme annee');
    expect(searchKey('École'), 'ecole');
    expect(searchKey('Cœur'), 'coeur');
  });

  test('le tri naturel place 7ème avant 10ème', () {
    final names = ['10ème A', '7ème B', 'Terminale', '7ème A']
      ..sort(compareNatural);
    expect(names, ['7ème A', '7ème B', '10ème A', 'Terminale']);
  });

  test('la date est écrite à la française', () {
    expect(formatDate(DateTime(2026, 3, 5)), '05/03/2026');
  });
}
