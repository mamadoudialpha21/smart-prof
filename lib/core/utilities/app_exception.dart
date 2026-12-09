/// Erreur dont le message peut être montré tel quel à l'enseignant.
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
