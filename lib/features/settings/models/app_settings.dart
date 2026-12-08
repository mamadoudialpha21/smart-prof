import 'package:flutter/material.dart';

import '../../../core/utilities/school_year.dart';

/// Préférences de l'enseignant.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.teacherName = '',
    this.schoolName = '',
    this.chosenSchoolYear,
  });

  final ThemeMode themeMode;
  final String teacherName;
  final String schoolName;

  /// `null` : l'année scolaire suit automatiquement le calendrier.
  final String? chosenSchoolYear;

  String schoolYear(DateTime now) => chosenSchoolYear ?? schoolYearFor(now);

  AppSettings withThemeMode(ThemeMode mode) => AppSettings(
    themeMode: mode,
    teacherName: teacherName,
    schoolName: schoolName,
    chosenSchoolYear: chosenSchoolYear,
  );
}
