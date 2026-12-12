import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_prof/core/database/app_database.dart';
import 'package:smart_prof/core/database/migrations.dart';
import 'package:smart_prof/features/grades/models/subject.dart';
import 'package:smart_prof/features/grades/services/subject_repository.dart';
import 'package:smart_prof/features/schedule/models/lesson.dart';
import 'package:smart_prof/features/schedule/services/lesson_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/seed.dart';

void main() {
  late Directory folder;
  late String path;

  setUp(() async {
    sqfliteFfiInit();
    folder = await Directory.systemTemp.createTemp('smart_prof_db');
    path = p.join(folder.path, 'test.db');
  });

  tearDown(() async {
    await folder.delete(recursive: true);
  });

  test('les migrations sont numérotées 1, 2, 3...', () {
    for (var i = 0; i < appMigrations.length; i++) {
      expect(appMigrations[i].version, i + 1);
    }
  });

  test('une nouvelle base reçoit le schéma courant', () async {
    final db = await openAppDatabase(databaseFactoryFfi, path);
    expect(await db.getVersion(), appMigrations.last.version);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = 'classrooms'",
    );
    expect(tables.length, 1);
    await db.close();
  });

  test('une nouvelle base contient toutes les tables', () async {
    final db = await openAppDatabase(databaseFactoryFfi, path);
    final names = {
      for (final row in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        row['name']! as String,
    };
    expect(
      names,
      containsAll([
        'classrooms',
        'students',
        'student_transfers',
        'attendance_records',
        'subjects',
        'evaluations',
        'grades',
        'lessons',
        'calendar_events',
      ]),
    );
    await db.close();
  });

  test('passer de la version 3 à la 4 conserve classes et élèves', () async {
    var db = await openAppDatabase(
      databaseFactoryFfi,
      path,
      migrations: appMigrations.sublist(0, 3),
    );
    expect(await db.getVersion(), 3);
    final classroom = await seedClassroom(db);
    await seedStudent(db, classroom.id, last: 'Barry', first: 'Aly');
    await db.close();

    db = await openAppDatabase(databaseFactoryFfi, path);
    expect(await db.getVersion(), appMigrations.last.version);
    expect((await db.query('classrooms')).single['name'], '7ème A');
    expect((await db.query('students')).single['last_name'], 'BARRY');
    expect(await db.query('subjects'), isEmpty);

    // Les nouvelles tables fonctionnent, et la suppression en cascade est active.
    await SubjectRepository(db).create(
      SubjectDraft(classroomId: classroom.id, name: 'Maths', coefficient: 4),
    );
    expect(await db.query('subjects'), hasLength(1));
    await db.delete('classrooms', where: 'id = ?', whereArgs: [classroom.id]);
    expect(await db.query('subjects'), isEmpty);
    await db.close();
  });

  test('passer de la version 4 à la 5 conserve les notes', () async {
    var db = await openAppDatabase(
      databaseFactoryFfi,
      path,
      migrations: appMigrations.sublist(0, 4),
    );
    expect(await db.getVersion(), 4);
    final classroom = await seedClassroom(db);
    await SubjectRepository(db).create(
      SubjectDraft(classroomId: classroom.id, name: 'Maths', coefficient: 4),
    );
    await db.close();

    db = await openAppDatabase(databaseFactoryFfi, path);
    expect(await db.getVersion(), appMigrations.last.version);
    expect((await db.query('subjects')).single['name'], 'Maths');
    expect(await db.query('lessons'), isEmpty);
    expect(await db.query('calendar_events'), isEmpty);

    await LessonRepository(db).create(
      LessonDraft(
        classroomId: classroom.id,
        title: 'Maths',
        weekday: 1,
        startMinutes: 480,
        endMinutes: 540,
      ),
    );
    expect(await db.query('lessons'), hasLength(1));
    await db.delete('classrooms', where: 'id = ?', whereArgs: [classroom.id]);
    expect(await db.query('lessons'), isEmpty);
    await db.close();
  });

  test('une mise à jour du schéma conserve les données', () async {
    var db = await openAppDatabase(databaseFactoryFfi, path);
    await db.insert('classrooms', {
      'name': '7ème A',
      'name_key': '7eme a',
      'level': '7ème année',
      'school_year': '2026-2027',
      'created_at': '2026-12-08T08:00:00.000',
      'updated_at': '2026-12-08T08:00:00.000',
    });
    await db.close();

    final next = appMigrations.last.version + 1;
    db = await openAppDatabase(
      databaseFactoryFfi,
      path,
      migrations: [
        ...appMigrations,
        Migration(next, ['ALTER TABLE classrooms ADD COLUMN essai TEXT']),
      ],
    );
    expect(await db.getVersion(), next);
    final rows = await db.query('classrooms');
    expect(rows.single['name'], '7ème A');
    expect(rows.single.containsKey('essai'), isTrue);
    await db.close();
  });

  test('une base plus récente est refusée sans être modifiée', () async {
    var db = await openAppDatabase(databaseFactoryFfi, path);
    await db.setVersion(appMigrations.last.version + 5);
    await db.close();

    await expectLater(
      openAppDatabase(databaseFactoryFfi, path),
      throwsA(anything),
    );

    db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), appMigrations.last.version + 5);
    await db.close();
  });
}
