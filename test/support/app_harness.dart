import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_prof/app.dart';
import 'package:smart_prof/core/services/photo_picker.dart';
import 'package:smart_prof/core/services/photo_store.dart';
import 'package:smart_prof/core/utilities/school_year.dart';
import 'package:smart_prof/features/attendance/providers/attendance_providers.dart';
import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/providers/classroom_providers.dart';
import 'package:smart_prof/features/grades/providers/grade_providers.dart';
import 'package:smart_prof/features/schedule/providers/schedule_providers.dart';
import 'package:smart_prof/features/settings/providers/settings_providers.dart';
import 'package:smart_prof/features/settings/services/settings_repository.dart';
import 'package:smart_prof/features/students/models/student.dart';
import 'package:smart_prof/features/students/providers/student_providers.dart';

import 'in_memory_classroom_repository.dart';
import 'in_memory_grades.dart';
import 'in_memory_schedule.dart';
import 'in_memory_students.dart';

/// Photos factices : rien n'est écrit sur le disque.
class FakePhotoStore implements PhotoStore {
  final saved = <String>[];
  final deleted = <String>[];

  @override
  File? fileFor(String? name) => null;

  @override
  Future<String> save(Uint8List bytes) async {
    final name = 'photo_${saved.length + 1}.png';
    saved.add(name);
    return name;
  }

  @override
  Future<void> delete(String? name) async {
    if (name != null) deleted.add(name);
  }

  @override
  Future<void> deleteUnused(Set<String> inUse) async {}
}

/// Données et réglages d'un test d'interface.
class TestApp {
  final classrooms = InMemoryClassroomRepository();
  final students = InMemoryStudentRepository();
  final attendance = InMemoryAttendanceRepository();
  final photos = FakePhotoStore();
  final grades = InMemoryGradesData();
  late final schedule = InMemoryScheduleData(classrooms);

  /// Octets renvoyés par le sélecteur de photo (`null` : l'utilisateur annule).
  Uint8List? pickedPhoto;

  /// Crée une classe de l'année scolaire en cours.
  Future<Classroom> addClassroom([String name = '7ème A']) => classrooms.create(
    ClassroomDraft(
      name: name,
      level: '7ème année',
      schoolYear: schoolYearFor(DateTime.now()),
    ),
  );

  Future<Student> addStudent(
    int classroomId,
    String last,
    String first, {
    Sex sex = Sex.male,
    String? matricule,
  }) => students.create(
    StudentDraft(
      lastName: last,
      firstName: first,
      sex: sex,
      classroomId: classroomId,
      matricule: matricule,
    ),
  );
}

Future<void> pumpApp(WidgetTester tester, TestApp app) async {
  // Écran de téléphone en hauteur (540 x 1200 points).
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        classroomRepositoryProvider.overrideWithValue(app.classrooms),
        studentRepositoryProvider.overrideWithValue(app.students),
        attendanceRepositoryProvider.overrideWithValue(app.attendance),
        subjectRepositoryProvider.overrideWithValue(app.grades.subjects),
        evaluationRepositoryProvider.overrideWithValue(app.grades.evaluations),
        gradeRepositoryProvider.overrideWithValue(app.grades.grades),
        lessonRepositoryProvider.overrideWithValue(app.schedule.lessons),
        eventRepositoryProvider.overrideWithValue(app.schedule.events),
        photoStoreProvider.overrideWithValue(app.photos),
        photoPickerProvider.overrideWithValue(() async => app.pickedPhoto),
        settingsRepositoryProvider.overrideWithValue(
          SettingsRepository(preferences),
        ),
      ],
      child: const SmartProfApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder navDestination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
