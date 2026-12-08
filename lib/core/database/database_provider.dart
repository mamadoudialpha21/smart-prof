import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common/sqlite_api.dart';

/// Base ouverte au démarrage (voir main.dart).
final databaseProvider = Provider<Database>(
  (ref) => throw StateError('databaseProvider doit être fourni au démarrage'),
);
