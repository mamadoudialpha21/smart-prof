import '../../../core/utilities/numbers.dart';
import '../../../core/utilities/text_utils.dart';
import '../../students/models/student.dart';
import '../models/evaluation.dart';
import '../models/grade.dart';
import '../models/subject.dart';

/// Calcul des moyennes et des classements. Aucune dépendance à Flutter ni à
/// SQLite : tout est calculé à partir de listes déjà lues.
///
/// Règles (voir docs/CALCULS.md) :
/// - une note absente est ignorée, jamais comptée comme zéro ;
/// - une note est ramenée à la base choisie (note / barème × base) ;
/// - moyenne de matière = moyenne pondérée par les coefficients des
///   évaluations ; moyenne générale = moyenne pondérée par les coefficients
///   des matières, sur les matières où l'élève a au moins une note ;
/// - moyenne annuelle = moyenne simple des trimestres qui ont une moyenne ;
/// - les calculs gardent toute leur précision ; l'arrondi à 2 décimales ne
///   sert qu'à l'affichage et au classement.

/// Trimestre 1, 2 ou 3, ou année entière.
class GradePeriod {
  const GradePeriod.trimester(int this.trimester)
    : assert(trimester >= 1 && trimester <= 3);

  const GradePeriod.annual() : trimester = null;

  final int? trimester;

  bool get isAnnual => trimester == null;

  String get label => trimester == null ? 'Annuel' : 'Trimestre $trimester';

  @override
  bool operator ==(Object other) =>
      other is GradePeriod && other.trimester == trimester;

  @override
  int get hashCode => trimester.hashCode;
}

class SubjectResult {
  const SubjectResult({
    required this.subject,
    required this.average,
    required this.gradeCount,
    this.rank,
  });

  final Subject subject;

  /// `null` : l'élève n'a aucune note dans cette matière sur la période.
  final double? average;

  /// Nombre de notes prises en compte.
  final int gradeCount;

  /// Rang dans la matière (ex æquo possibles), `null` sans moyenne.
  final int? rank;
}

class StudentResult {
  const StudentResult({
    required this.student,
    required this.subjects,
    required this.general,
    required this.periodsCounted,
    this.rank,
  });

  final Student student;
  final List<SubjectResult> subjects;
  final double? general;

  /// Trimestres ayant servi au calcul (0 à 3 ; 1 pour un trimestre).
  final int periodsCounted;

  /// `null` : pas de moyenne, donc pas de rang (affiché « NC »).
  final int? rank;

  int get subjectsCounted => subjects.where((s) => s.average != null).length;

  /// Moyenne calculée avec moins de matières que la classe n'en a.
  bool get isPartial => general != null && subjectsCounted < subjects.length;
}

class SubjectStats {
  const SubjectStats({
    required this.subject,
    required this.average,
    required this.highest,
    required this.lowest,
    required this.count,
  });

  final Subject subject;
  final double? average;
  final double? highest;
  final double? lowest;

  /// Nombre d'élèves ayant une moyenne dans la matière.
  final int count;
}

class ClassStats {
  const ClassStats({
    required this.average,
    required this.highest,
    required this.lowest,
    required this.passRate,
    required this.withAverage,
    required this.total,
    required this.passMark,
  });

  final double? average;
  final double? highest;
  final double? lowest;

  /// Pourcentage d'élèves à la moyenne ([passMark] ou plus), `null` sans moyenne.
  final double? passRate;
  final int withAverage;
  final int total;

  /// Moyenne d'admission : la moitié de la base.
  final double passMark;
}

class PeriodResults {
  const PeriodResults({
    required this.period,
    required this.base,
    required this.results,
    required this.stats,
    required this.subjectStats,
  });

  final GradePeriod period;
  final double base;

  /// Classés : rang croissant, puis les élèves sans moyenne par ordre alphabétique.
  final List<StudentResult> results;
  final ClassStats stats;
  final List<SubjectStats> subjectStats;
}

/// Ramène une note à la base choisie : 8 sur 10 donne 16 sur 20.
double normalizeScore(double score, double maxScore, double base) =>
    score / maxScore * base;

/// Moyenne pondérée, ou `null` s'il n'y a rien à moyenner.
double? weightedMean(Iterable<(double value, double weight)> items) {
  var sum = 0.0;
  var weights = 0.0;
  for (final (value, weight) in items) {
    sum += value * weight;
    weights += weight;
  }
  return weights > 0 ? sum / weights : null;
}

/// Rangs avec ex æquo : 15, 15, 12 donne 1, 1, 3. Comparaison faite sur les
/// valeurs arrondies à 2 décimales, comme à l'affichage.
Map<K, int> rankValues<K>(Map<K, double> values) {
  final entries = values.entries.toList()
    ..sort((a, b) => roundTo(b.value).compareTo(roundTo(a.value)));
  final ranks = <K, int>{};
  for (var i = 0; i < entries.length; i++) {
    final tied =
        i > 0 && roundTo(entries[i].value) == roundTo(entries[i - 1].value);
    ranks[entries[i].key] = tied ? ranks[entries[i - 1].key]! : i + 1;
  }
  return ranks;
}

PeriodResults computeResults({
  required GradePeriod period,
  required double base,
  required List<Subject> subjects,
  required List<Evaluation> evaluations,
  required List<Grade> grades,
  required List<Student> students,
}) {
  final subjectIds = {for (final s in subjects) s.id};
  final evaluationsBySubject = <int, List<Evaluation>>{};
  for (final e in evaluations) {
    if (subjectIds.contains(e.subjectId)) {
      evaluationsBySubject.putIfAbsent(e.subjectId, () => []).add(e);
    }
  }
  final scores = <(int, int), double>{
    for (final g in grades) (g.evaluationId, g.studentId): g.score,
  };

  /// Moyennes de matière d'un élève pour un trimestre : id → (moyenne, nb notes).
  Map<int, (double, int)> trimesterSubjects(int studentId, int trimester) {
    final result = <int, (double, int)>{};
    for (final subject in subjects) {
      final items = <(double, double)>[];
      for (final e
          in evaluationsBySubject[subject.id] ?? const <Evaluation>[]) {
        if (e.trimester != trimester) continue;
        final score = scores[(e.id, studentId)];
        if (score == null) continue;
        items.add((normalizeScore(score, e.maxScore, base), e.coefficient));
      }
      final average = weightedMean(items);
      if (average != null) result[subject.id] = (average, items.length);
    }
    return result;
  }

  double? generalOf(Map<int, (double, int)> bySubject) => weightedMean([
    for (final subject in subjects)
      if (bySubject[subject.id] case (final average, _))
        (average, subject.coefficient),
  ]);

  final raw = <int, _Raw>{};
  for (final student in students) {
    final Map<int, (double, int)> bySubject;
    final double? general;
    final int counted;
    if (period.isAnnual) {
      final perTrimester = [
        for (var t = 1; t <= 3; t++) trimesterSubjects(student.id, t),
      ];
      final generals = [for (final t in perTrimester) ?generalOf(t)];
      counted = generals.length;
      general = generals.isEmpty
          ? null
          : generals.reduce((a, b) => a + b) / generals.length;
      bySubject = {};
      for (final subject in subjects) {
        final parts = [
          for (final t in perTrimester)
            if (t[subject.id] != null) t[subject.id]!,
        ];
        if (parts.isEmpty) continue;
        bySubject[subject.id] = (
          parts.map((p) => p.$1).reduce((a, b) => a + b) / parts.length,
          parts.map((p) => p.$2).reduce((a, b) => a + b),
        );
      }
    } else {
      bySubject = trimesterSubjects(student.id, period.trimester!);
      general = generalOf(bySubject);
      counted = general == null ? 0 : 1;
    }
    // Un élève archivé sans aucune note n'apparaît pas dans les résultats.
    if (student.isArchived && bySubject.isEmpty) continue;
    raw[student.id] = _Raw(student, bySubject, general, counted);
  }

  final generalRanks = rankValues({
    for (final r in raw.values)
      if (r.general != null) r.student.id: r.general!,
  });
  final subjectRanks = {
    for (final subject in subjects)
      subject.id: rankValues({
        for (final r in raw.values)
          if (r.bySubject[subject.id] != null)
            r.student.id: r.bySubject[subject.id]!.$1,
      }),
  };

  final results = [
    for (final r in raw.values)
      StudentResult(
        student: r.student,
        subjects: [
          for (final subject in subjects)
            SubjectResult(
              subject: subject,
              average: r.bySubject[subject.id]?.$1,
              gradeCount: r.bySubject[subject.id]?.$2 ?? 0,
              rank: subjectRanks[subject.id]![r.student.id],
            ),
        ],
        general: r.general,
        periodsCounted: r.periodsCounted,
        rank: generalRanks[r.student.id],
      ),
  ];
  results.sort((a, b) {
    final ra = a.rank;
    final rb = b.rank;
    if (ra != null && rb != null) {
      final byRank = ra.compareTo(rb);
      if (byRank != 0) return byRank;
    } else if (ra != null) {
      return -1;
    } else if (rb != null) {
      return 1;
    }
    return compareNatural(a.student.fullName, b.student.fullName);
  });

  return PeriodResults(
    period: period,
    base: base,
    results: results,
    stats: _classStats(results, base),
    subjectStats: [
      for (final subject in subjects)
        _subjectStats(subject, [
          for (final r in results)
            ?r.subjects.firstWhere((s) => s.subject.id == subject.id).average,
        ]),
    ],
  );
}

class _Raw {
  _Raw(this.student, this.bySubject, this.general, this.periodsCounted);

  final Student student;
  final Map<int, (double, int)> bySubject;
  final double? general;
  final int periodsCounted;
}

ClassStats _classStats(List<StudentResult> results, double base) {
  final generals = [
    for (final r in results)
      if (r.general != null) r.general!,
  ];
  final passMark = base / 2;
  if (generals.isEmpty) {
    return ClassStats(
      average: null,
      highest: null,
      lowest: null,
      passRate: null,
      withAverage: 0,
      total: results.length,
      passMark: passMark,
    );
  }
  final passing = generals.where((g) => roundTo(g) >= passMark).length;
  return ClassStats(
    average: generals.reduce((a, b) => a + b) / generals.length,
    highest: generals.reduce((a, b) => a > b ? a : b),
    lowest: generals.reduce((a, b) => a < b ? a : b),
    passRate: passing / generals.length * 100,
    withAverage: generals.length,
    total: results.length,
    passMark: passMark,
  );
}

SubjectStats _subjectStats(Subject subject, List<double> averages) {
  if (averages.isEmpty) {
    return SubjectStats(
      subject: subject,
      average: null,
      highest: null,
      lowest: null,
      count: 0,
    );
  }
  return SubjectStats(
    subject: subject,
    average: averages.reduce((a, b) => a + b) / averages.length,
    highest: averages.reduce((a, b) => a > b ? a : b),
    lowest: averages.reduce((a, b) => a < b ? a : b),
    count: averages.length,
  );
}

/// Appréciation proposée pour une moyenne, quelle que soit la base
/// (seuils proportionnels : 16/20 = 8/10 = « Très bien »).
String? appreciationFor(double? average, double base) {
  if (average == null) return null;
  final ratio = roundTo(average) / base;
  if (ratio >= 0.8) return 'Très bien';
  if (ratio >= 0.7) return 'Bien';
  if (ratio >= 0.6) return 'Assez bien';
  if (ratio >= 0.5) return 'Passable';
  if (ratio >= 0.4) return 'Insuffisant';
  return 'Faible';
}

/// Libellé du rang : « 1er », « 2e »… ou « NC » sans moyenne.
String formatRank(int? rank) => rank == null
    ? 'NC'
    : rank == 1
    ? '1er'
    : '${rank}e';
