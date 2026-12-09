import 'dates.dart';

/// Période de dates, bornes comprises.
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) {
    final day = dateOnly(date);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '${isoDate(start)} → ${isoDate(end)}';
}

/// Découpage de l'année scolaire en trois trimestres.
///
/// Chaque trimestre commence le 1er du mois choisi et dure jusqu'au début du
/// suivant ; le dernier va jusqu'à la veille de la rentrée suivante.
class SchoolPeriods {
  SchoolPeriods(this.schoolYear, {List<int> startMonths = defaultStartMonths})
    : startMonths = List.unmodifiable(startMonths) {
    final error = validate(startMonths);
    if (error != null) throw ArgumentError(error);
  }

  /// Septembre, janvier, avril.
  static const defaultStartMonths = <int>[9, 1, 4];

  final String schoolYear;
  final List<int> startMonths;

  /// `null` si les trois mois se suivent dans l'ordre de l'année scolaire.
  static String? validate(List<int> months) {
    if (months.length != 3 || months.any((m) => m < 1 || m > 12)) {
      return 'Choisissez un mois de début pour chaque trimestre.';
    }
    int distance(int month) => (month - months[0] + 12) % 12;
    if (distance(months[1]) == 0 ||
        distance(months[2]) <= distance(months[1])) {
      return 'Les trimestres doivent commencer dans l’ordre, à des mois '
          'différents.';
    }
    return null;
  }

  int get _startYear => int.parse(schoolYear.substring(0, 4));

  DateTime _startOf(int index) {
    final month = startMonths[index];
    final year = month >= startMonths[0] ? _startYear : _startYear + 1;
    return DateTime(year, month, 1);
  }

  DateTime _lastDayBefore(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);

  DateTime get _nextSchoolYearStart =>
      DateTime(_startYear + 1, startMonths[0], 1);

  /// [number] vaut 1, 2 ou 3.
  DateRange trimester(int number) {
    if (number < 1 || number > 3) throw RangeError.range(number, 1, 3);
    final next = number < 3 ? _startOf(number) : _nextSchoolYearStart;
    return DateRange(_startOf(number - 1), _lastDayBefore(next));
  }

  DateRange get year =>
      DateRange(_startOf(0), _lastDayBefore(_nextSchoolYearStart));

  /// Numéro du trimestre qui contient [date], ou `null` hors de l'année.
  int? trimesterOf(DateTime date) {
    for (var number = 1; number <= 3; number++) {
      if (trimester(number).contains(date)) return number;
    }
    return null;
  }
}
