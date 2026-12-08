import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/school_levels.dart';
import '../../../core/utilities/school_year.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/page_body.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/classroom.dart';
import '../providers/classroom_providers.dart';
import '../services/classroom_repository.dart';
import '../services/classroom_validator.dart';

/// Création (sans [classroomId]) ou modification d'une classe.
class ClassroomFormScreen extends ConsumerWidget {
  const ClassroomFormScreen({this.classroomId, super.key});

  final int? classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = classroomId;
    if (id == null) return const _ClassroomForm();

    return ref
        .watch(classroomsProvider)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: ErrorView(onRetry: () => ref.invalidate(classroomsProvider)),
          ),
          data: (all) {
            for (final classroom in all) {
              if (classroom.id == id) return _ClassroomForm(initial: classroom);
            }
            return Scaffold(
              appBar: AppBar(),
              body: const Center(
                child: EmptyState(
                  icon: Icons.help_outline,
                  title: 'Classe introuvable',
                  message: 'Cette classe n’existe plus.',
                ),
              ),
            );
          },
        );
  }
}

class _ClassroomForm extends ConsumerStatefulWidget {
  const _ClassroomForm({this.initial});

  final Classroom? initial;

  @override
  ConsumerState<_ClassroomForm> createState() => _ClassroomFormState();
}

class _ClassroomFormState extends ConsumerState<_ClassroomForm> {
  static const _otherLevel = 'Autre niveau';

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _customLevel;
  late final TextEditingController _capacity;
  late final TextEditingController _description;
  late final List<String> _years;
  late String _year;
  String? _level;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final now = DateTime.now();
    final isListed = initial != null && schoolLevels.contains(initial.level);
    _level = initial == null ? null : (isListed ? initial.level : _otherLevel);
    _name = TextEditingController(text: initial?.name);
    _customLevel = TextEditingController(
      text: initial == null || isListed ? '' : initial.level,
    );
    _capacity = TextEditingController(text: initial?.capacity?.toString());
    _description = TextEditingController(text: initial?.description);
    _year = initial?.schoolYear ?? ref.read(settingsProvider).schoolYear(now);
    _years = schoolYearChoices(now, extra: [_year]);
  }

  @override
  void dispose() {
    _name.dispose();
    _customLevel.dispose();
    _capacity.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final notifier = ref.read(classroomsProvider.notifier);
    final initial = widget.initial;
    final draft = ClassroomDraft(
      name: _name.text,
      level: _level == _otherLevel ? _customLevel.text : _level!,
      schoolYear: _year,
      capacity: int.tryParse(_capacity.text.trim()),
      description: _description.text,
    );

    try {
      if (initial == null) {
        await notifier.create(draft);
      } else {
        await notifier.edit(initial.id, draft);
      }
      if (mounted) router.pop();
      showMessage(
        messenger,
        initial == null ? 'Classe créée.' : 'Classe modifiée.',
      );
    } on ClassroomException catch (error) {
      showMessage(messenger, error.message);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      showMessage(messenger, 'L’enregistrement a échoué. Réessayez.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Nouvelle classe' : 'Modifier la classe',
        ),
      ),
      body: Form(
        key: _formKey,
        child: PageBody(
          children: [
            TextFormField(
              key: const Key('classroom-name'),
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              maxLength: ClassroomValidator.maxNameLength,
              decoration: const InputDecoration(
                labelText: 'Nom de la classe *',
                hintText: 'Exemple : 7ème A',
              ),
              validator: ClassroomValidator.name,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('classroom-level'),
              initialValue: _level,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Niveau scolaire *'),
              items: [
                for (final level in [...schoolLevels, _otherLevel])
                  DropdownMenuItem(value: level, child: Text(level)),
              ],
              onChanged: (value) => setState(() => _level = value),
              validator: ClassroomValidator.level,
            ),
            if (_level == _otherLevel) ...[
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('classroom-custom-level'),
                controller: _customLevel,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Précisez le niveau *',
                ),
                validator: ClassroomValidator.level,
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('classroom-year'),
              initialValue: _year,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Année scolaire *'),
              items: [
                for (final year in _years)
                  DropdownMenuItem(value: year, child: Text(year)),
              ],
              onChanged: (value) => setState(() => _year = value ?? _year),
              validator: ClassroomValidator.schoolYear,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('classroom-capacity'),
              controller: _capacity,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Effectif prévu (facultatif)',
              ),
              validator: ClassroomValidator.capacityText,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('classroom-description'),
              controller: _description,
              minLines: 2,
              maxLines: 4,
              maxLength: ClassroomValidator.maxDescriptionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description (facultative)',
              ),
              validator: ClassroomValidator.description,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('classroom-save'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
