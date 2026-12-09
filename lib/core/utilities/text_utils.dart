const _accents = <String, String>{
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'ç': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ñ': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'ý': 'y', 'ÿ': 'y',
  'œ': 'oe', 'æ': 'ae', '’': "'",
};

/// Supprime les espaces en trop (début, fin et doublons).
String collapseSpaces(String input) =>
    input.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Clé de comparaison : sans majuscules, sans accents, sans espaces en trop.
/// Utilisée pour la recherche et pour détecter les doublons.
String searchKey(String input) {
  final lower = collapseSpaces(input).toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    // Accents « décomposés » (caractères combinants) : on les ignore.
    if (rune >= 0x0300 && rune <= 0x036f) continue;
    final character = String.fromCharCode(rune);
    buffer.write(_accents[character] ?? character);
  }
  return buffer.toString();
}

/// Compare deux textes en lisant les nombres comme des nombres :
/// « 7ème A » vient avant « 10ème A ».
int compareNatural(String a, String b) {
  final chunks = RegExp(r'\d+|\D+');
  final left = chunks.allMatches(searchKey(a)).map((m) => m[0]!).toList();
  final right = chunks.allMatches(searchKey(b)).map((m) => m[0]!).toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final leftNumber = int.tryParse(left[i]);
    final rightNumber = int.tryParse(right[i]);
    final result = leftNumber != null && rightNumber != null
        ? leftNumber.compareTo(rightNumber)
        : left[i].compareTo(right[i]);
    if (result != 0) return result;
  }
  return left.length.compareTo(right.length);
}

/// Date au format français JJ/MM/AAAA.
String formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}

/// Majuscule à chaque mot : « mamadou alpha » devient « Mamadou Alpha ».
/// Les traits d'union et apostrophes séparent aussi les mots.
String titleCase(String input) {
  return collapseSpaces(input).replaceAllMapped(RegExp(r"[^\s\-']+"), (match) {
    final word = match[0]!;
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  });
}

/// Initiales (deux au plus) d'un nom complet.
String initialsOf(String fullName) {
  final words = collapseSpaces(
    fullName,
  ).split(' ').where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final first = words.first[0].toUpperCase();
  return words.length == 1 ? first : first + words.last[0].toUpperCase();
}

/// Pourcentage avec une décimale et virgule : 87,5 %.
String formatPercent(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(1).replaceAll('.', ',')} %';
