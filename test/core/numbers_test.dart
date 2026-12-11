import 'package:flutter_test/flutter_test.dart';
import 'package:smart_prof/core/utilities/numbers.dart';

void main() {
  test('lecture : virgule ou point, rien d’autre', () {
    expect(parseDecimal('12,5'), 12.5);
    expect(parseDecimal(' 12.5 '), 12.5);
    expect(parseDecimal('0'), 0);
    expect(parseDecimal('-3'), -3);
    expect(parseDecimal('1 2'), 12);
    expect(parseDecimal('-0,5'), -0.5);
    for (final bad in [
      '',
      ' ',
      'abc',
      '12abc',
      '1e5',
      'NaN',
      'Infinity',
      '1,2,3',
      ',5',
      '5,',
      null,
    ]) {
      expect(parseDecimal(bad), isNull, reason: '"$bad"');
    }
  });

  test('au plus deux décimales', () {
    expect(hasAtMostDecimals(12.25), isTrue);
    expect(hasAtMostDecimals(12), isTrue);
    expect(hasAtMostDecimals(0.1 + 0.2), isTrue);
    expect(hasAtMostDecimals(12.255), isFalse);
    expect(hasAtMostDecimals(12.001), isFalse);
  });

  test('arrondi : la moitié vers le haut, sans erreur binaire', () {
    expect(roundTo(12.345), 12.35);
    expect(roundTo(1.005), 1.01);
    expect(roundTo(2.675), 2.68);
    expect(roundTo(12.344), 12.34);
    expect(roundTo(-1.005), -1.01);
    expect(roundTo(10), 10);
  });

  test('affichage des notes et des moyennes', () {
    expect(formatScore(12), '12');
    expect(formatScore(12.5), '12,5');
    expect(formatScore(12.25), '12,25');
    expect(formatScore(0), '0');
    expect(formatAverage(12), '12,00');
    expect(formatAverage(12.345), '12,35');
    expect(formatAverage(null), '—');
    expect(formatAverage(0), '0,00');
  });
}
