import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_revision.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/photo_store.dart';
import '../models/student.dart';
import '../services/student_repository.dart';

final studentRepositoryProvider = Provider<StudentRepository>(
  (ref) => StudentRepository(ref.watch(databaseProvider)),
);

/// Tous les élèves, archivés compris. Relue après chaque modification.
final studentsProvider = FutureProvider<List<Student>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(studentRepositoryProvider).fetchAll();
});

final studentProvider = Provider.family<AsyncValue<Student?>, int>(
  (ref, id) => ref
      .watch(studentsProvider)
      .whenData((all) => all.where((s) => s.id == id).firstOrNull),
);

final studentHistoryProvider = FutureProvider.family<List<TransferEntry>, int>((
  ref,
  id,
) {
  ref.watch(dataRevisionProvider);
  return ref.watch(studentRepositoryProvider).history(id);
});

final studentControllerProvider = Provider<StudentController>(
  StudentController.new,
);

/// Modifications des élèves : écrit dans SQLite, puis prévient les écrans.
class StudentController {
  StudentController(this._ref);

  final Ref _ref;

  StudentRepository get _repository => _ref.read(studentRepositoryProvider);

  void _changed() => _ref.read(dataRevisionProvider.notifier).bump();

  Future<Student> create(StudentDraft draft) async {
    final student = await _repository.create(draft);
    _changed();
    return student;
  }

  Future<Student> update(Student before, StudentDraft draft) async {
    final student = await _repository.update(before.id, draft);
    _changed();
    if (before.photo != student.photo) {
      await _ref.read(photoStoreProvider).delete(before.photo);
    }
    return student;
  }

  Future<void> setArchived(Student student, {required bool archived}) async {
    await _repository.setArchived(student.id, archived: archived);
    _changed();
  }

  Future<void> delete(Student student) async {
    await _repository.delete(student.id);
    _changed();
    await _ref.read(photoStoreProvider).delete(student.photo);
  }
}
