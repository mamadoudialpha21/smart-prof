import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utilities/school_periods.dart';
import '../../../core/utilities/school_year.dart';
import '../../../core/utilities/text_utils.dart';
import '../../grades/services/grade_validator.dart';
import '../models/app_settings.dart';

/// Lecture et écriture des préférences (SharedPreferences).
class SettingsRepository {
  SettingsRepository(this._preferences);

  static const _themeKey = 'theme_mode';
  static const _teacherKey = 'teacher_name';
  static const _schoolKey = 'school_name';
  static const _yearKey = 'school_year';
  static const _trimestersKey = 'trimester_start_months';
  static const _averageBaseKey = 'average_base';

  final SharedPreferences _preferences;

  AppSettings load() {
    final theme = _preferences.getString(_themeKey);
    final year = _preferences.getString(_yearKey);
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == theme,
        orElse: () => ThemeMode.system,
      ),
      teacherName: _preferences.getString(_teacherKey) ?? '',
      schoolName: _preferences.getString(_schoolKey) ?? '',
      chosenSchoolYear: year != null && isValidSchoolYear(year) ? year : null,
      trimesterStartMonths: _readTrimesters(),
      averageBase: _readAverageBase(),
    );
  }

  /// Une valeur illisible ou hors limites revient à la base par défaut (20).
  int _readAverageBase() {
    // `get` et non `getInt` : une valeur d'un autre type ne doit pas planter.
    final stored = _preferences.get(_averageBaseKey);
    return stored is int &&
            GradeValidator.averageBase(stored.toDouble()) == null
        ? stored
        : AppSettings.defaultAverageBase;
  }

  /// Une valeur illisible ou incohérente revient aux mois par défaut.
  List<int> _readTrimesters() {
    final months = (_preferences.getString(_trimestersKey) ?? '')
        .split(',')
        .map(int.tryParse)
        .toList();
    if (months.contains(null)) return SchoolPeriods.defaultStartMonths;
    final valid = [for (final month in months) month!];
    return SchoolPeriods.validate(valid) == null
        ? List.unmodifiable(valid)
        : SchoolPeriods.defaultStartMonths;
  }

  Future<void> save(AppSettings settings) async {
    final error = SchoolPeriods.validate(settings.trimesterStartMonths);
    if (error != null) throw ArgumentError(error);
    final baseError = GradeValidator.averageBase(
      settings.averageBase.toDouble(),
    );
    if (baseError != null) throw ArgumentError(baseError);
    await _preferences.setInt(_averageBaseKey, settings.averageBase);
    await _preferences.setString(
      _trimestersKey,
      settings.trimesterStartMonths.join(','),
    );
    await _preferences.setString(_themeKey, settings.themeMode.name);
    await _preferences.setString(
      _teacherKey,
      collapseSpaces(settings.teacherName),
    );
    await _preferences.setString(
      _schoolKey,
      collapseSpaces(settings.schoolName),
    );
    final year = settings.chosenSchoolYear;
    if (year == null) {
      await _preferences.remove(_yearKey);
    } else {
      await _preferences.setString(_yearKey, year);
    }
  }
}
