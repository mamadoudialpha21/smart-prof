import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../models/classroom.dart';
import '../providers/classroom_providers.dart';
import '../services/classroom_list.dart';
import '../widgets/classroom_card.dart';

class ClassroomsScreen extends ConsumerStatefulWidget {
  const ClassroomsScreen({super.key});

  @override
  ConsumerState<ClassroomsScreen> createState() => _ClassroomsScreenState();
}

class _ClassroomsScreenState extends ConsumerState<ClassroomsScreen> {
  final _search = TextEditingController();
  String? _year;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final classrooms = ref.watch(classroomsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mes classes')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-classroom',
        onPressed: () => context.push(Routes.newClassroom),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle classe'),
      ),
      body: classrooms.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            ErrorView(onRetry: () => ref.invalidate(classroomsProvider)),
        data: _content,
      ),
    );
  }

  Widget _content(List<Classroom> all) {
    if (all.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.class_outlined,
            title: 'Aucune classe',
            message: 'Appuyez sur « Nouvelle classe » pour créer la première.',
          ),
        ),
      );
    }

    final years = all.map((c) => c.schoolYear).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    // L'année filtrée peut avoir disparu après une suppression.
    final year = years.contains(_year) ? _year : null;
    final visible = filterClassrooms(
      all,
      query: _search.text,
      schoolYear: year,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                key: const Key('classroom-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Rechercher une classe',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer la recherche',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
            if (years.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final option in <String?>[null, ...years])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(option ?? 'Toutes les années'),
                          selected: year == option,
                          onSelected: (_) => setState(() => _year = option),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: visible.isEmpty
                  ? const SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.search_off,
                        title: 'Aucun résultat',
                        message: 'Aucune classe ne correspond à la recherche.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: visible.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) =>
                          ClassroomCard(classroom: visible[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
