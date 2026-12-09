import '../../../core/utilities/dates.dart';

enum AttendanceStatus {
  present('present', 'Présent', 'P'),
  absent('absent', 'Absent', 'A'),
  late('late', 'Retard', 'R'),
  excused('excused', 'Absence justifiée', 'J');

  const AttendanceStatus(this.code, this.label, this.letter);

  final String code;
  final String label;
  final String letter;

  /// Absent ou absence justifiée.
  bool get isAbsence => this == absent || this == excused;

  /// Présent ou en retard : l'élève était bien là.
  bool get wasThere => this == present || this == late;

  static AttendanceStatus fromCode(String code) =>
      values.firstWhere((status) => status.code == code);
}

/// Une ligne d'appel enregistrée.
class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.classroomId,
    required this.studentId,
    required this.date,
    required this.session,
    required this.status,
    this.reason,
  });

  factory AttendanceRecord.fromRow(Map<String, Object?> row) =>
      AttendanceRecord(
        id: row['id']! as int,
        classroomId: row['classroom_id']! as int,
        studentId: row['student_id']! as int,
        date: parseIsoDate(row['date']! as String),
        session: row['session']! as int,
        status: AttendanceStatus.fromCode(row['status']! as String),
        reason: row['reason'] as String?,
      );

  final int id;
  final int classroomId;
  final int studentId;
  final DateTime date;

  /// Numéro de la séance dans la journée (1 à 10).
  final int session;
  final AttendanceStatus status;
  final String? reason;
}

/// Statut d'un élève dans un appel en cours de saisie.
class AttendanceEntry {
  const AttendanceEntry({
    required this.studentId,
    required this.status,
    this.reason,
  });

  final int studentId;
  final AttendanceStatus status;
  final String? reason;
}

/// Critères de recherche dans l'historique.
class AttendanceFilter {
  const AttendanceFilter({
    this.classroomId,
    this.studentId,
    this.from,
    this.to,
    this.statuses = const {},
  });

  final int? classroomId;
  final int? studentId;
  final DateTime? from;
  final DateTime? to;

  /// Vide : tous les statuts.
  final Set<AttendanceStatus> statuses;

  @override
  bool operator ==(Object other) =>
      other is AttendanceFilter &&
      other.classroomId == classroomId &&
      other.studentId == studentId &&
      other.from == from &&
      other.to == to &&
      other.statuses.length == statuses.length &&
      other.statuses.containsAll(statuses);

  @override
  int get hashCode => Object.hash(
    classroomId,
    studentId,
    from,
    to,
    Object.hashAllUnordered(statuses),
  );
}
