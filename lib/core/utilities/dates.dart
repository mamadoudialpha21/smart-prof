const monthNamesFr = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// Du lundi (index 0) au dimanche (index 6), comme `DateTime.weekday - 1`.
const weekdayNamesFr = <String>[
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

String _two(int value) => value.toString().padLeft(2, '0');

/// Date au format AAAA-MM-JJ, utilisé dans la base de données.
String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

/// Lit AAAA-MM-JJ ; renvoie `null` si le texte n'est pas une vraie date.
DateTime? tryParseIsoDate(String? value) {
  if (value == null) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

DateTime parseIsoDate(String value) =>
    tryParseIsoDate(value) ?? (throw FormatException('Date invalide : $value'));

/// Date sans l'heure.
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String capitalizeFirst(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// Exemple : « lundi 8 décembre 2026 ».
String formatLongDate(DateTime date) =>
    '${weekdayNamesFr[date.weekday - 1]} ${date.day} '
    '${monthNamesFr[date.month - 1]} ${date.year}';

/// Exemple : « Décembre 2026 ».
String formatMonthYear(int year, int month) =>
    '${capitalizeFirst(monthNamesFr[month - 1])} $year';

/// Âge en années complètes à la date [today].
int ageOn(DateTime birth, DateTime today) {
  var age = today.year - birth.year;
  final birthdayPassed =
      today.month > birth.month ||
      (today.month == birth.month && today.day >= birth.day);
  if (!birthdayPassed) age--;
  return age;
}
