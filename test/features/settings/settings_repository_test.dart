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
}
