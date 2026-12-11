import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_prof/features/settings/models/app_settings.dart';
import 'package:smart_prof/features/settings/services/settings_repository.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<SettingsRepository> open() async =>
      SettingsRepository(await SharedPreferences.getInstance());

  test('valeurs par défaut', () async {
    final settings = (await open()).load();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.teacherName, '');
    expect(settings.chosenSchoolYear, isNull);
    expect(settings.schoolYear(DateTime(2026, 12)), '2026-2027');
  });

  test('enregistre et relit les préférences', () async {
    final repository = await open();
    await repository.save(
      const AppSettings(
        themeMode: ThemeMode.dark,
        teacherName: '  M.   Diallo ',
        schoolName: 'Groupe scolaire',
        chosenSchoolYear: '2025-2026',
      ),
    );
    var settings = repository.load();
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.teacherName, 'M. Diallo');
    expect(settings.schoolName, 'Groupe scolaire');
    expect(settings.chosenSchoolYear, '2025-2026');

    await repository.save(const AppSettings());
    settings = repository.load();
    expect(settings.chosenSchoolYear, isNull);
  });

  test('les mois des trimestres sont enregistrés et validés', () async {
    final repository = await open();
    expect(repository.load().trimesterStartMonths, [9, 1, 4]);

    await repository.save(const AppSettings(trimesterStartMonths: [10, 2, 5]));
    expect(repository.load().trimesterStartMonths, [10, 2, 5]);
    expect(
      repository.load().periods('2026-2027').trimester(1).start,
      DateTime(2026, 10),
    );

    expect(
      () => repository.save(const AppSettings(trimesterStartMonths: [9, 9, 4])),
      throwsA(isA<ArgumentError>()),
    );
    expect(repository.load().trimesterStartMonths, [10, 2, 5]);
  });

  test(
    'une valeur enregistrée illisible revient aux mois par défaut',
    () async {
      SharedPreferences.setMockInitialValues({
        'trimester_start_months': '4,1,9',
      });
      expect((await open()).load().trimesterStartMonths, [9, 1, 4]);
      SharedPreferences.setMockInitialValues({'trimester_start_months': 'a,b'});
      expect((await open()).load().trimesterStartMonths, [9, 1, 4]);
    },
  );

  test('la base des moyennes vaut 20 par défaut et se règle', () async {
    final repository = await open();
    expect(repository.load().averageBase, 20);

    await repository.save(const AppSettings(averageBase: 10));
    expect(repository.load().averageBase, 10);

    // Les autres réglages ne l'effacent pas.
    await repository.save(repository.load().withThemeMode(ThemeMode.dark));
    expect(repository.load().averageBase, 10);
    await repository.save(
      repository.load().withIdentity(
        teacherName: 'M. Diallo',
        schoolName: '',
        chosenSchoolYear: null,
      ),
    );
    expect(repository.load().averageBase, 10);
  });

  test('une base invalide est refusée à l’enregistrement', () async {
    final repository = await open();
    await repository.save(const AppSettings(averageBase: 10));
    for (final bad in [0, 4, 101, -20]) {
      expect(
        () => repository.save(AppSettings(averageBase: bad)),
        throwsA(isA<ArgumentError>()),
        reason: '$bad',
      );
    }
    expect(repository.load().averageBase, 10);
  });

  test('une base enregistrée illisible revient à 20', () async {
    SharedPreferences.setMockInitialValues({'average_base': 3});
    expect((await open()).load().averageBase, 20);
    SharedPreferences.setMockInitialValues({'average_base': 500});
    expect((await open()).load().averageBase, 20);
    SharedPreferences.setMockInitialValues({'average_base': 'vingt'});
    expect((await open()).load().averageBase, 20);
  });
}
