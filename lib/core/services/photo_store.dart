import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Photos des élèves, enregistrées dans le stockage privé de l'application.
///
/// La base ne garde que le nom du fichier : les photos suivent donc les
/// sauvegardes et ne dépendent d'aucun chemin de l'appareil.
abstract interface class PhotoStore {
  /// Fichier de la photo, ou `null` si le nom est vide ou invalide.
  File? fileFor(String? name);

  /// Réduit l'image, l'enregistre et renvoie son nom de fichier.
  Future<String> save(Uint8List bytes);

  Future<void> delete(String? name);

  /// Supprime les photos qu'aucun élève n'utilise plus (annulations,
  /// remplacements interrompus).
  Future<void> deleteUnused(Set<String> inUse);
}

final photoStoreProvider = Provider<PhotoStore>(
  (ref) => throw StateError('photoStoreProvider doit être fourni au démarrage'),
);
