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
  static const settings = '/parametres';
  static const about = '/a-propos';

  static String classroom(int id) => '/classe/$id';

  static String editClassroom(int id) => '/modifier-classe/$id';
}
