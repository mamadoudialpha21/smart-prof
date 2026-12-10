import 'package:sqflite_common/sqlite_api.dart';

import 'photo_store.dart';

/// Supprime les photos qu'aucun élève n'utilise (ajout annulé, remplacement
/// interrompu). À appeler au démarrage, une fois la base ouverte.
Future<void> deleteUnusedPhotos(Database db, PhotoStore store) async {
  final rows = await db.query(
    'students',
    columns: ['photo'],
    where: 'photo IS NOT NULL',
  );
  await store.deleteUnused({for (final row in rows) row['photo']! as String});
}
