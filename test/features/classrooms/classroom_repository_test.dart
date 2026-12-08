import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/services/classroom_repository.dart';
import 'package:smart_prof/features/classrooms/services/sqlite_classroom_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/test_database.dart';

const _draft = ClassroomDraft(
  name: '7ème A',
  level: '7ème année',
  schoolYear: '2026-2027',
  capacity: 45,
  description: 'Salle 3',
);

Matcher _refused(String part) => throwsA(
  isA<ClassroomException>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  late Database db;
  late SqliteClassroomRepository repository;
  var now = DateTime(2026, 12, 8, 8);

  setUp(() async {
    now = DateTime(2026, 12, 8, 8);
    db = await openTestDatabase();
    repository = SqliteClassroomRepository(db, clock: () => now);
  });

  tearDown(() async {
    await db.close();
  });

  test('crée une classe et nettoie les espaces', () async {
    final created = await repository.create(
      const ClassroomDraft(
        name: '  7ème    A ',
        level: ' 7ème année ',
        schoolYear: '2026-2027',
        description: '   ',
      ),
    );
    expect(created.id, greaterThan(0));
    expect(created.name, '7ème A');
    expect(created.level, '7ème année');
    expect(created.capacity, isNull);
    expect(created.description, isNull);
    expect(created.createdAt, now);
    expect((await repository.fetchAll()).single.name, '7ème A');
  });

  test('refuse deux fois le même nom la même année', () async {
    await repository.create(_draft);
    await expectLater(
      repository.create(
        const ClassroomDraft(
          name: '7EME a',
          level: '7ème année',
          schoolYear: '2026-2027',
        ),
      ),
      _refused('déjà'),
    );
    expect((await repository.fetchAll()).length, 1);
  });

  test('accepte le même nom une autre année', () async {
    await repository.create(_draft);
    await repository.create(
      const ClassroomDraft(
        name: '7ème A',
        level: '7ème année',
        schoolYear: '2025-2026',
      ),
    );
    final years = (await repository.fetchAll()).map((c) => c.schoolYear);
    expect(years.toList(), ['2026-2027', '2025-2026']);
  });

  test('modifie une classe en gardant sa date de création', () async {
    final created = await repository.create(_draft);
    now = DateTime(2026, 12, 9, 10);
    final updated = await repository.update(
      created.id,
      const ClassroomDraft(
        name: '7ème B',
        level: '7ème année',
        schoolYear: '2026-2027',
      ),
    );
    expect(updated.name, '7ème B');
    expect(updated.capacity, isNull);
    expect(updated.createdAt, created.createdAt);
    expect(updated.updatedAt, now);
  });

  test('refuse de renommer vers un nom déjà pris', () async {
    await repository.create(_draft);
    final other = await repository.create(
      const ClassroomDraft(
        name: '7ème B',
        level: '7ème année',
        schoolYear: '2026-2027',
      ),
    );
    await expectLater(repository.update(other.id, _draft), _refused('déjà'));
    final names = (await repository.fetchAll()).map((c) => c.name);
    expect(names.toList(), ['7ème A', '7ème B']);
  });

  test('supprime uniquement la classe demandée', () async {
    final first = await repository.create(_draft);
    await repository.create(
      const ClassroomDraft(
        name: '8ème A',
        level: '8ème année',
        schoolYear: '2026-2027',
      ),
    );
    await repository.delete(first.id);
    expect((await repository.fetchAll()).single.name, '8ème A');
    await expectLater(repository.delete(first.id), _refused('n’existe plus'));
    await expectLater(
      repository.update(first.id, _draft),
      _refused('n’existe plus'),
    );
  });

  test('refuse les saisies invalides sans rien enregistrer', () async {
    const invalid = [
      ClassroomDraft(name: ' ', level: '7ème', schoolYear: '2026-2027'),
      ClassroomDraft(name: 'A', level: '', schoolYear: '2026-2027'),
      ClassroomDraft(name: 'A', level: '7ème', schoolYear: '2026'),
      ClassroomDraft(
        name: 'A',
        level: '7ème',
        schoolYear: '2026-2027',
        capacity: 0,
      ),
      ClassroomDraft(
        name: 'A',
        level: '7ème',
        schoolYear: '2026-2027',
        capacity: 501,
      ),
    ];
    for (final draft in invalid) {
      await expectLater(
        repository.create(draft),
        throwsA(isA<ClassroomException>()),
      );
    }
    expect((await repository.fetchAll()).length, 0);
  });

  test('le texte saisi ne peut pas altérer la base', () async {
    const name = "A'); DROP TABLE classrooms; --";
    await repository.create(
      const ClassroomDraft(
        name: name,
        level: '7ème année',
        schoolYear: '2026-2027',
      ),
    );
    expect((await repository.fetchAll()).single.name, name);
  });

  test('les données restent après fermeture de la base', () async {
    final folder = await Directory.systemTemp.createTemp('smart_prof_keep');
    final path = p.join(folder.path, 'test.db');

    var file = await openTestDatabase(path);
    await SqliteClassroomRepository(file).create(_draft);
    await file.close();

    file = await openTestDatabase(path);
    final saved = await SqliteClassroomRepository(file).fetchAll();
    expect(saved.single.name, '7ème A');
    expect(saved.single.capacity, 45);
    expect(saved.single.description, 'Salle 3');
    await file.close();
    await folder.delete(recursive: true);
  });
}
