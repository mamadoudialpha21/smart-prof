/// Année scolaire au format « AAAA-AAAA ».
///
/// À partir du mois d'août, on prépare l'année qui commence.
String schoolYearFor(DateTime date) {
  final start = date.month >= DateTime.august ? date.year : date.year - 1;
  return '$start-${start + 1}';
}

bool isValidSchoolYear(String value) {
  final match = RegExp(r'^(\d{4})-(\d{4})$').firstMatch(value);
  if (match == null) return false;
  final start = int.parse(match[1]!);
  final end = int.parse(match[2]!);
  return start >= 2000 && start <= 2100 && end == start + 1;
}

/// Années proposées dans les listes : les deux précédentes, l'année en cours,
/// la suivante, plus celles déjà utilisées. De la plus récente à la plus ancienne.
List<String> schoolYearChoices(
  DateTime now, {
  Iterable<String> extra = const [],
}) {
  final current = int.parse(schoolYearFor(now).substring(0, 4));
  final years = <String>{
    for (var start = current - 2; start <= current + 1; start++)
      '$start-${start + 1}',
    ...extra.where(isValidSchoolYear),
  };
  return years.toList()..sort((a, b) => b.compareTo(a));
}
