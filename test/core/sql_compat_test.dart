import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Trouve le dossier `lib` du projet, quel que soit l'endroit d'où le test
/// est lancé.
Directory _lib() {
  final fromEnv = Platform.environment['SMART_PROF_ROOT'];
  var dir = Directory(fromEnv ?? Directory.current.path);
  for (var i = 0; i < 6; i++) {
    final lib = Directory(p.join(dir.path, 'lib'));
    if (File(p.join(dir.path, 'pubspec.yaml')).existsSync() &&
        lib.existsSync()) {
      return lib;
    }
    dir = dir.parent;
  }
  throw StateError('Dossier lib introuvable');
}

void main() {
  // Android 7 à 9 embarquent un SQLite ancien (3.9 à 3.22). Les tests tournent
  // sur un SQLite récent : ils ne verraient pas ces fonctions-là échouer.
  const forbidden = <String, String>{
    r'ON\s+CONFLICT': 'upsert (SQLite 3.24)',
    r'\bRETURNING\b': 'RETURNING (SQLite 3.35)',
    r'\bOVER\s*\(': 'fonctions de fenêtre (SQLite 3.25)',
    r'DROP\s+COLUMN': 'DROP COLUMN (SQLite 3.35)',
    r'RENAME\s+COLUMN': 'RENAME COLUMN (SQLite 3.25)',
    r'VACUUM\s+INTO': 'VACUUM INTO (SQLite 3.27)',
    r'\bjson_\w+\(': 'JSON1',
    r'\bGENERATED\b': 'colonnes générées (SQLite 3.31)',
    r'\bNULLS\s+(FIRST|LAST)\b': 'NULLS FIRST/LAST (SQLite 3.30)',
    r'\bFILTER\s*\(\s*WHERE': 'FILTER (SQLite 3.30)',
  };

  test('le SQL n’emploie aucune fonction absente des anciens Android', () {
    final problems = <String>[];
    for (final file in _lib().listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      // Les lignes de commentaire peuvent citer ces mots pour les interdire.
      final text = file
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      forbidden.forEach((pattern, label) {
        if (RegExp(pattern, caseSensitive: false).hasMatch(text)) {
          problems.add('${p.relative(file.path, from: _lib().path)} : $label');
        }
      });
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
