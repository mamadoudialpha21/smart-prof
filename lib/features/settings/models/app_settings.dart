import 'package:flutter/material.dart';

import '../../../core/utilities/school_periods.dart';
import '../../../core/utilities/school_year.dart';

/// Préférences de l'enseignant.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.teacherName = '',
    this.schoolName = '',
    this.chosenSchoolYear,
    this.trimesterStartMonths = SchoolPeriods.defaultStartMonths,
  });

  final ThemeMode themeMode;
  final String teacherName;
  final String schoolName;

  /// `null` : l'année scolaire suit automatiquement le calendrier.
  final String? chosenSchoolYear;

  /// Mois de début des trois trimestres (septembre, janvier, avril par défaut).
  final List<int> trimesterStartMonths;

  String schoolYear(DateTime now) => chosenSchoolYear ?? schoolYearFor(now);

  /// Trimestres de l'année scolaire [schoolYear].
  SchoolPeriods periods(String schoolYear) =>
      SchoolPeriods(schoolYear, startMonths: trimesterStartMonths);

  AppSettings withThemeMode(ThemeMode mode) => AppSettings(
    themeMode: mode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
    trimesterStartMonths: trimesterStartMonths,
  );

  AppSettings withTrimesterStartMonths(List<int> months) => AppSettings(
    themeMode: themeMode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
    trimesterStartMonths: List.unmodifiable(months),
  );
}
