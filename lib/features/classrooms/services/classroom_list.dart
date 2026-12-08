import '../../../core/utilities/text_utils.dart';
import '../models/classroom.dart';

/// Tri : année la plus récente d'abord, puis nom (ordre naturel).
List<Classroom> sortClassrooms(Iterable<Classroom> classrooms) {
  return classrooms.toList()..sort((a, b) {
    final byYear = b.schoolYear.compareTo(a.schoolYear);
    return byYear != 0 ? byYear : compareNatural(a.name, b.name);
  });
}

/// Recherche sur le nom et le niveau (sans tenir compte des accents) et
/// filtre facultatif par année scolaire.
List<Classroom> filterClassrooms(
  List<Classroom> classrooms, {
  String query = '',
  String? schoolYear,
}) {
  final key = searchKey(query);
  return [
    for (final classroom in classrooms)
      if ((schoolYear == null || classroom.schoolYear == schoolYear) &&
          (key.isEmpty || _matches(classroom, key)))
        classroom,
  ];
}

/// Le nom contient le texte cherché, ou chaque mot cherché commence un mot du
/// nom ou du niveau. Une lettre seule placée après un autre mot doit être un
/// mot entier : « 7ème A » ne doit pas trouver « 7ème B, 7ème année ».
bool _matches(Classroom classroom, String key) {
  if (searchKey(classroom.name).contains(key)) return true;
  final words = searchKey('${classroom.name} ${classroom.level}').split(' ');
  final wanted = key.split(' ');
  for (var i = 0; i < wanted.length; i++) {
    final term = wanted[i];
    final found = i > 0 && term.length == 1
        ? words.contains(term)
        : words.any((word) => word.startsWith(term));
    if (!found) return false;
  }
  return true;
}

/// Somme des effectifs prévus, ou `null` si aucun n'est renseigné.
int? totalCapacity(Iterable<Classroom> classrooms) {
  final values = classrooms.map((c) => c.capacity).whereType<int>();
  return values.isEmpty ? null : values.fold<int>(0, (sum, v) => sum + v);
}
