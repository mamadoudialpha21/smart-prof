import 'package:smart_prof/features/classrooms/models/classroom.dart';
import 'package:smart_prof/features/classrooms/services/classroom_list.dart';
import 'package:smart_prof/features/classrooms/services/classroom_repository.dart';

/// Remplace SQLite dans les tests d'interface uniquement.
/// La version SQLite est testée dans classroom_repository_test.dart.
class InMemoryClassroomRepository implements ClassroomRepository {
  final _classrooms = <int, Classroom>{};
  var _nextId = 1;

  int get count => _classrooms.length;

  @override
  Future<List<Classroom>> fetchAll() async =>
      sortClassrooms(_classrooms.values);

  @override
  Future<Classroom> create(ClassroomDraft draft) async =>
      _store(_nextId++, draft);

  @override
  Future<Classroom> update(int id, ClassroomDraft draft) async {
    if (!_classrooms.containsKey(id)) {
      throw const ClassroomException.notFound();
    }
    return _store(id, draft);
  }

  @override
  Future<void> delete(int id) async {
    if (_classrooms.remove(id) == null) {
      throw const ClassroomException.notFound();
    }
  }

  @override
  Future<ClassroomImpact> impact(int id) async => const ClassroomImpact();

  Classroom _store(int id, ClassroomDraft draft) {
    final clean = draft.normalized();
    return _classrooms[id] = Classroom(
      id: id,
      name: clean.name,
      level: clean.level,
      schoolYear: clean.schoolYear,
      capacity: clean.capacity,
      description: clean.description,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }
}
