// Lecture et écriture des nombres saisis par l’enseignant.

/// Lit un nombre écrit avec une virgule ou un point (« 12,5 » ou « 12.5 »).
/// Renvoie `null` si le texte n'est pas un nombre ordinaire : vide, lettres,
/// notation scientifique, infini…
double? parseDecimal(String? text) {
  final clean = (text ?? '').trim().replaceAll(',', '.').replaceAll(' ', '');
  if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(clean)) return null;
  final value = double.tryParse(clean);
  return value != null && value.isFinite ? value : null;
}

/// Vrai si le nombre a au plus [places] décimales (12.25 : oui, 12.255 : non).
bool hasAtMostDecimals(double value, [int places = 2]) {
  final scaled = value * _pow10(places);
  return (scaled - scaled.roundToDouble()).abs() < 1e-7;
}

/// Arrondi à [places] décimales, la moitié vers le haut (12,345 → 12,35).
double roundTo(double value, [int places = 2]) {
  final factor = _pow10(places);
  final scaled = value * factor;
  // Corrige les erreurs binaires : 1.005 * 100 vaut 100.49999999999999.
  final adjusted = scaled + (scaled >= 0 ? 1e-9 : -1e-9);
  return adjusted.roundToDouble() / factor;
}

/// Note écrite sans zéros inutiles : 12 → « 12 », 12.5 → « 12,5 ».
String formatScore(double value) {
  final rounded = roundTo(value);
  final text = rounded.toStringAsFixed(2);
  final trimmed = text.contains('.')
      ? text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : text;
  return trimmed.replaceAll('.', ',');
}

/// Moyenne toujours écrite avec deux décimales : 12 → « 12,00 ».
/// `null` (pas de moyenne) s'écrit « — » : ce n'est jamais un zéro.
String formatAverage(double? value) => value == null
    ? '—'
    : roundTo(value).toStringAsFixed(2).replaceAll('.', ',');

double _pow10(int places) {
  var result = 1.0;
  for (var i = 0; i < places; i++) {
    result *= 10;
  }
  return result;
}
