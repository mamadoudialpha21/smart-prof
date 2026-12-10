import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compteur augmenté après chaque modification des données.
///
/// Les écrans qui lisent SQLite surveillent ce compteur : une modification
/// faite dans un module (suppression d'une classe, d'un élève, nouvel appel…)
/// met à jour tous les autres sans qu'ils aient à se connaître.
final dataRevisionProvider = NotifierProvider<DataRevision, int>(
  DataRevision.new,
);

class DataRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
