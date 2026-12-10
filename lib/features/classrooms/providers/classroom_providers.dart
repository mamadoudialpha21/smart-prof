import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_revision.dart';
import '../../../core/database/database_provider.dart';
import '../models/classroom.dart';
import '../services/classroom_repository.dart';
import '../services/sqlite_classroom_repository.dart';

final classroomRepositoryProvider = Provider<ClassroomRepository>(
  (ref) => SqliteClassroomRepository(ref.watch(databaseProvider)),
);

final classroomsProvider =
    AsyncNotifierProvider<ClassroomsNotifier, List<Classroom>>(
      ClassroomsNotifier.new,
    );

/// Liste des classes ; elle est relue dans SQLite après chaque modification.
class ClassroomsNotifier extends AsyncNotifier<List<Classroom>> {
  ClassroomRepository get _repository => ref.read(classroomRepositoryProvider);

  @override
  Future<List<Classroom>> build() =>
      ref.watch(classroomRepositoryProvider).fetchAll();

  Future<void> create(ClassroomDraft draft) async {
    await _repository.create(draft);
    await _reload();
  }

  Future<void> edit(int id, ClassroomDraft draft) async {
    await _repository.update(id, draft);
    await _reload();
  }

  Future<void> remove(int id) async {
    await _repository.delete(id);
    // La suppression emporte les élèves et les présences de la classe.
    ref.read(dataRevisionProvider.notifier).bump();
    await _reload();
  }

  Future<void> _reload() async {
    state = AsyncData(await _repository.fetchAll());
  }
}
