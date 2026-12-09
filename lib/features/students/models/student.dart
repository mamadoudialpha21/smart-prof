import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';

enum Sex {
  male('M', 'Garçon'),
  female('F', 'Fille');

  const Sex(this.code, this.label);

  final String code;
  final String label;

  static Sex fromCode(String code) =>
      values.firstWhere((sex) => sex.code == code);
}

/// Un élève enregistré dans la base.
class Student {
  const Student({
    required this.id,
    required this.matricule,
    required this.lastName,
    required this.firstName,
    required this.sex,
    required this.classroomId,
    required this.createdAt,
    required this.updatedAt,
    this.birthDate,
    this.parentName,
    this.parentPhone,
    this.address,
    this.photo,
    this.archivedAt,
  });

  factory Student.fromRow(Map<String, Object?> row) => Student(
    id: row['id']! as int,
    matricule: row['matricule']! as String,
    lastName: row['last_name']! as String,
    firstName: row['first_name']! as String,
    sex: Sex.fromCode(row['sex']! as String),
    classroomId: row['classroom_id']! as int,
    birthDate: tryParseIsoDate(row['birth_date'] as String?),
    parentName: row['parent_name'] as String?,
    parentPhone: row['parent_phone'] as String?,
    address: row['address'] as String?,
    photo: row['photo'] as String?,
    archivedAt: row['archived_at'] == null
        ? null
        : DateTime.parse(row['archived_at']! as String),
    createdAt: DateTime.parse(row['created_at']! as String),
    updatedAt: DateTime.parse(row['updated_at']! as String),
  );

  final int id;
  final String matricule;
  final String lastName;
  final String firstName;
  final Sex sex;
  final int classroomId;
  final DateTime? birthDate;
  final String? parentName;
  final String? parentPhone;
  final String? address;

  /// Nom du fichier de la photo dans le dossier des photos de l'application.
  final String? photo;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isArchived => archivedAt != null;

  /// « DIALLO Mamadou » : le nom de famille d'abord, comme sur les listes.
  String get fullName => '$lastName $firstName';

  String get initials => initialsOf('$firstName $lastName');
}

/// Données saisies dans le formulaire, avant enregistrement.
class StudentDraft {
  const StudentDraft({
    required this.lastName,
    required this.firstName,
    required this.sex,
    required this.classroomId,
    this.matricule,
    this.birthDate,
    this.parentName,
    this.parentPhone,
    this.address,
    this.photo,
  });

  final String lastName;
  final String firstName;
  final Sex sex;
  final int classroomId;

  /// Vide : un matricule est attribué automatiquement.
  final String? matricule;
  final DateTime? birthDate;
  final String? parentName;
  final String? parentPhone;
  final String? address;
  final String? photo;

  static String? _clean(String? value) {
    final text = value == null ? null : collapseSpaces(value);
    return text == null || text.isEmpty ? null : text;
  }

  /// Nettoie les espaces, met le nom en majuscules et les prénoms en
  /// capitales initiales ; un champ vide devient « aucun ».
  StudentDraft normalized() => StudentDraft(
    lastName: collapseSpaces(lastName).toUpperCase(),
    firstName: titleCase(firstName),
    sex: sex,
    classroomId: classroomId,
    matricule: _clean(matricule)?.toUpperCase(),
    birthDate: birthDate == null ? null : dateOnly(birthDate!),
    parentName: _clean(parentName),
    parentPhone: _clean(parentPhone),
    address: _clean(address),
    photo: _clean(photo),
  );
}

/// Ce qui disparaîtra avec la suppression d'un élève.
class StudentImpact {
  const StudentImpact({this.attendanceRecords = 0, this.grades = 0});

  final int attendanceRecords;
  final int grades;

  bool get isEmpty => attendanceRecords == 0 && grades == 0;

  /// Phrase affichée dans la confirmation, ou `null` s'il n'y a rien.
  String? describe() {
    final parts = <String>[
      if (attendanceRecords > 0)
        '$attendanceRecords présence${attendanceRecords > 1 ? 's' : ''}',
      if (grades > 0) '$grades note${grades > 1 ? 's' : ''}',
    ];
    return parts.isEmpty ? null : parts.join(' et ');
  }
}

/// Un passage dans une classe (inscription ou changement de classe).
class TransferEntry {
  const TransferEntry({
    required this.toLabel,
    required this.movedAt,
    this.fromLabel,
  });

  final String? fromLabel;
  final String toLabel;
  final DateTime movedAt;
}
