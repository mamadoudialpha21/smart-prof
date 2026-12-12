/// Adresses internes de l'application.
abstract final class Routes {
  static const home = '/accueil';
  static const classrooms = '/classes';
  static const students = '/eleves';
  static const tracking = '/suivi';
  static const more = '/plus';

  static const newClassroom = '/nouvelle-classe';
  static const classroomPattern = '/classe/:id';
  static const editClassroomPattern = '/modifier-classe/:id';
  static const classStudentsPattern = '/classe/:id/eleves';
  static const newStudent = '/nouvel-eleve';
  static const studentPattern = '/eleve/:id';
  static const editStudentPattern = '/modifier-eleve/:id';
  static const call = '/appel';
  static const attendanceHistory = '/historique-presences';
  static const attendanceReport = '/rapport-presences';
  static const subjects = '/matieres';
  static const evaluations = '/evaluations';
  static const newEvaluation = '/nouvelle-evaluation';
  static const editEvaluationPattern = '/modifier-evaluation/:id';
  static const gradeEntryPattern = '/notes/:id';
  static const results = '/resultats';
  static const timetable = '/emploi-du-temps';
  static const newLesson = '/cours/nouveau';
  static const editLessonPattern = '/cours/:id/modifier';
  static const calendar = '/calendrier';
  static const newEvent = '/evenement/nouveau';
  static const editEventPattern = '/evenement/:id/modifier';
  static const settings = '/parametres';
  static const about = '/a-propos';

  static String classroom(int id) => '/classe/$id';

  static String editClassroom(int id) => '/modifier-classe/$id';

  static String classStudents(int classroomId) => '/classe/$classroomId/eleves';

  static String newStudentIn(int classroomId) =>
      '$newStudent?classe=$classroomId';

  static String student(int id) => '/eleve/$id';

  static String editStudent(int id) => '/modifier-eleve/$id';

  /// Appel d'une classe ; sans paramètre, l'écran propose de choisir.
  static String callFor({int? classroomId, String? isoDay, int? session}) =>
      _withQuery(call, {
        'classe': classroomId,
        'date': isoDay,
        'seance': session,
      });

  static String historyFor({int? classroomId, int? studentId}) => _withQuery(
    attendanceHistory,
    {'classe': classroomId, 'eleve': studentId},
  );

  static String reportFor({int? classroomId}) =>
      _withQuery(attendanceReport, {'classe': classroomId});

  static String subjectsFor({int? classroomId}) =>
      _withQuery(subjects, {'classe': classroomId});

  static String evaluationsFor({int? classroomId}) =>
      _withQuery(evaluations, {'classe': classroomId});

  static String newEvaluationIn(int classroomId) =>
      '$newEvaluation?classe=$classroomId';

  static String editEvaluation(int id) => '/modifier-evaluation/$id';

  /// Saisie des notes d'une évaluation.
  static String gradeEntry(int id) => '/notes/$id';

  static String resultsFor({int? classroomId, int? trimester}) =>
      _withQuery(results, {'classe': classroomId, 'trimestre': trimester});

  static String timetableFor({int? classroomId}) =>
      _withQuery(timetable, {'classe': classroomId});

  /// Nouveau cours ; [weekday] : 1 = lundi ... 7 = dimanche.
  static String newLessonOn({int? classroomId, int? weekday}) =>
      _withQuery(newLesson, {'classe': classroomId, 'jour': weekday});

  static String editLesson(int id) => '/cours/$id/modifier';

  /// Calendrier ouvert sur un jour (AAAA-MM-JJ) ; par défaut aujourd'hui.
  static String calendarOn({String? isoDay}) =>
      _withQuery(calendar, {'date': isoDay});

  static String newEventOn({String? isoDay}) =>
      _withQuery(newEvent, {'date': isoDay});

  static String editEvent(int id) => '/evenement/$id/modifier';

  static String _withQuery(String path, Map<String, Object?> query) {
    final parts = [
      for (final entry in query.entries)
        if (entry.value != null) '${entry.key}=${entry.value}',
    ];
    return parts.isEmpty ? path : '$path?${parts.join('&')}';
  }
}
