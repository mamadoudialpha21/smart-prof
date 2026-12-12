/// Heures de la journée, comptées en minutes depuis minuit (08:30 = 510).
/// 1440 (24:00) sert uniquement de fin de journée.
const minutesPerDay = 1440;

String _two(int value) => value.toString().padLeft(2, '0');

/// `510` -> `08:30`.
String formatMinutes(int minutes) =>
    '${_two(minutes ~/ 60)}:${_two(minutes % 60)}';

/// `08:00 – 09:30`.
String formatTimeRange(int start, int end) =>
    '${formatMinutes(start)} – ${formatMinutes(end)}';

/// `90` -> `1 h 30`, `45` -> `45 min`, `120` -> `2 h`.
String formatDuration(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h ${_two(rest)}';
}

/// Deux plages se chevauchent si elles partagent au moins un instant ; une
/// plage qui finit à l'heure où l'autre commence ne la chevauche pas.
bool minutesOverlap(int startA, int endA, int startB, int endB) =>
    startA < endB && startB < endA;
