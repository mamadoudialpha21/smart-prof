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
    this.averageBase = defaultAverageBase,
  });

  /// Les moyennes sont exprimées sur 20 tant que l'enseignant n'a rien choisi.
  static const defaultAverageBase = 20;

  final ThemeMode themeMode;
  final String teacherName;
  final String schoolName;

  /// `null` : l'année scolaire suit automatiquement le calendrier.
  final String? chosenSchoolYear;

  /// Mois de début des trois trimestres (septembre, janvier, avril par défaut).
  final List<int> trimesterStartMonths;

  /// Base des moyennes : toutes les notes sont ramenées sur 10, 20 ou autre.
  final int averageBase;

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
    averageBase: averageBase,
  );

  AppSettings withTrimesterStartMonths(List<int> months) => AppSettings(
    themeMode: themeMode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
    trimesterStartMonths: List.unmodifiable(months),
    averageBase: averageBase,
  );

  AppSettings withAverageBase(int base) => AppSettings(
    themeMode: themeMode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
    trimesterStartMonths: trimesterStartMonths,
    averageBase: base,
  );

  /// Nouvelle identité (enseignant, établissement, année) ; le reste est conservé.
  AppSettings withIdentity({
    required String teacherName,
    required String schoolName,
    required String? chosenSchoolYear,
  }) => AppSettings(
    themeMode: themeMode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
    trimesterStartMonths: trimesterStartMonths,
    averageBase: averageBase,
  );
}
