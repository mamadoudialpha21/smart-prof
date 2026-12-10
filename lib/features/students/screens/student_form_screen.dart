import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/services/photo_picker.dart';
import '../../../core/services/photo_store.dart';
import '../../../core/utilities/dates.dart';
import '../../../core/utilities/text_utils.dart';
import '../../../shared/helpers/actions.dart';
import '../../../shared/helpers/async_view.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_body.dart';
import '../../classrooms/models/classroom.dart';
import '../../classrooms/providers/classroom_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/student.dart';
import '../providers/student_providers.dart';
import '../services/student_validator.dart';

/// Création (sans [studentId]) ou modification d'un élève.
class StudentFormScreen extends ConsumerWidget {
  const StudentFormScreen({this.studentId, this.classroomId, super.key});

  final int? studentId;

  /// Classe proposée à la création.
  final int? classroomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classrooms = ref.watch(classroomsProvider);
    final id = studentId;
    final student = id == null ? null : ref.watch(studentProvider(id));
    final settings = ref.watch(settingsProvider);

    Widget wrap(Widget body) => Scaffold(appBar: AppBar(), body: body);

    return classrooms.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => wrap(
        const Center(
          child: EmptyState(
            icon: Icons.error_outline,
            title: 'Lecture impossible',
            message: 'Les classes n’ont pas pu être lues.',
          ),
        ),
      ),
      data: (classes) {
        if (classes.isEmpty) {
          return wrap(
            Center(
              child: EmptyState(
                icon: Icons.class_outlined,
                title: 'Créez d’abord une classe',
                message: 'Chaque élève appartient à une classe.',
                action: FilledButton.icon(
                  onPressed: () => context.push(Routes.newClassroom),
                  icon: const Icon(Icons.add),
                  label: const Text('Créer une classe'),
                ),
              ),
            ),
          );
        }
        if (student == null) {
          final year = settings.schoolYear(DateTime.now());
          final current = classes.where((c) => c.schoolYear == year).toList();
          final suggested = classes.any((c) => c.id == classroomId)
              ? classroomId
              : (current.length == 1 ? current.single.id : null);
          return _StudentForm(classes: classes, initialClassroomId: suggested);
        }
        return student.view(
          onRetry: () => ref.invalidate(studentsProvider),
          data: (found) {
            if (found == null) {
              return wrap(
                const Center(
                  child: EmptyState(
                    icon: Icons.help_outline,
                    title: 'Élève introuvable',
                    message: 'Cet élève n’existe plus.',
                  ),
                ),
              );
            }
            return _StudentForm(
              classes: classes,
              initial: found,
              initialClassroomId: found.classroomId,
            );
          },
        );
      },
    );
  }
}

class _StudentForm extends ConsumerStatefulWidget {
  const _StudentForm({
    required this.classes,
    required this.initialClassroomId,
    this.initial,
  });

  final List<Classroom> classes;
  final int? initialClassroomId;
  final Student? initial;

  @override
  ConsumerState<_StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends ConsumerState<_StudentForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _lastName;
  late final TextEditingController _firstName;
  late final TextEditingController _matricule;
  late final TextEditingController _parent;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  Sex? _sex;
  int? _classroomId;
  DateTime? _birthDate;
  String? _photo;
  bool _saving = false;
  bool _pickingPhoto = false;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _lastName = TextEditingController(text: s?.lastName);
    _firstName = TextEditingController(text: s?.firstName);
    _matricule = TextEditingController(text: s?.matricule);
    _parent = TextEditingController(text: s?.parentName);
    _phone = TextEditingController(text: s?.parentPhone);
    _address = TextEditingController(text: s?.address);
    _sex = s?.sex;
    _classroomId = widget.initialClassroomId;
    _birthDate = s?.birthDate;
    _photo = s?.photo;
  }

  @override
  void dispose() {
    for (final controller in [
      _lastName,
      _firstName,
      _matricule,
      _parent,
      _phone,
      _address,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(today.year - 12, today.month),
      firstDate: DateTime(today.year - StudentValidator.maxAgeYears),
      lastDate: today,
      helpText: 'Date de naissance',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked != null) setState(() => _birthDate = dateOnly(picked));
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    final messenger = ScaffoldMessenger.of(context);
    final store = ref.read(photoStoreProvider);
    final picker = ref.read(photoPickerProvider);
    final previous = _photo;
    final before = widget.initial?.photo;
    String? stored;
    final ok = await guarded(messenger, () async {
      final bytes = await picker();
      if (bytes != null) stored = await store.save(bytes);
    }, failure: 'La photo n’a pas pu être ajoutée. Réessayez.');
    if (ok && stored != null) {
      // Une photo choisie puis remplacée avant l'enregistrement est inutile.
      if (previous != null && previous != before) await store.delete(previous);
      if (mounted) setState(() => _photo = stored);
    }
    if (mounted) setState(() => _pickingPhoto = false);
  }

  Future<void> _removePhoto() async {
    final current = _photo;
    if (current != null && current != widget.initial?.photo) {
      await ref.read(photoStoreProvider).delete(current);
    }
    if (mounted) setState(() => _photo = null);
  }

  Future<void> _save() async {
    if (_saving) return;
    final valid = _formKey.currentState!.validate();
    if (!valid) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final controller = ref.read(studentControllerProvider);
    final initial = widget.initial;
    final draft = StudentDraft(
      lastName: _lastName.text,
      firstName: _firstName.text,
      sex: _sex!,
      classroomId: _classroomId!,
      matricule: _matricule.text,
      birthDate: _birthDate,
      parentName: _parent.text,
      parentPhone: _phone.text,
      address: _address.text,
      photo: _photo,
    );
    setState(() => _saving = true);
    final ok = await guarded(
      messenger,
      () async {
        if (initial == null) {
          await controller.create(draft);
        } else {
          await controller.update(initial, draft);
        }
      },
      success: initial == null ? 'Élève ajouté.' : 'Élève modifié.',
      failure: 'L’enregistrement a échoué. Réessayez.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final theme = Theme.of(context);
    final photoFile = ref.watch(photoStoreProvider).fileFor(_photo);
    final hasPhoto = photoFile != null && photoFile.existsSync();
    final today = dateOnly(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Modifier l’élève' : 'Nouvel élève'),
      ),
      body: Form(
        key: _formKey,
        child: PageBody(
          children: [
            Center(
              child: CircleAvatar(
                radius: 48,
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.14,
                ),
                foregroundImage: hasPhoto ? FileImage(photoFile) : null,
                child: Icon(
                  Icons.person,
                  size: 48,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  key: const Key('student-photo-pick'),
                  onPressed: _pickingPhoto ? null : _pickPhoto,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(_photo == null ? 'Ajouter une photo' : 'Changer'),
                ),
                if (_photo != null)
                  TextButton.icon(
                    key: const Key('student-photo-remove'),
                    onPressed: _removePhoto,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Retirer'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('student-last-name'),
              controller: _lastName,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              maxLength: StudentValidator.maxNameLength,
              decoration: const InputDecoration(labelText: 'Nom *'),
              validator: StudentValidator.lastName,
            ),
            const SizedBox(height: 4),
            TextFormField(
              key: const Key('student-first-name'),
              controller: _firstName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: StudentValidator.maxNameLength,
              decoration: const InputDecoration(labelText: 'Prénom *'),
              validator: StudentValidator.firstName,
            ),
            const SizedBox(height: 4),
            FormField<Sex>(
              key: const Key('student-sex'),
              initialValue: _sex,
              validator: (value) =>
                  value == null ? 'Choisissez garçon ou fille.' : null,
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<Sex>(
                    emptySelectionAllowed: true,
                    showSelectedIcon: false,
                    segments: [
                      for (final sex in Sex.values)
                        ButtonSegment(value: sex, label: Text(sex.label)),
                    ],
                    selected: {?field.value},
                    onSelectionChanged: (selection) {
                      final value = selection.isEmpty ? null : selection.first;
                      field.didChange(value);
                      setState(() => _sex = value);
                    },
                  ),
                  if (field.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 12),
                      child: Text(
                        field.errorText!,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('student-classroom'),
              initialValue: _classroomId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Classe *'),
              items: [
                for (final c in widget.classes)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text('${c.name} (${c.schoolYear})'),
                  ),
              ],
              onChanged: (value) => setState(() => _classroomId = value),
              validator: (value) =>
                  value == null ? 'Choisissez une classe.' : null,
            ),
            if (editing &&
                _classroomId != null &&
                _classroomId != widget.initial!.classroomId)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Le changement de classe sera ajouté à l’historique de '
                  'l’élève. Ses présences passées restent dans l’ancienne '
                  'classe.',
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('student-matricule'),
              controller: _matricule,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              maxLength: StudentValidator.maxMatriculeLength,
              decoration: InputDecoration(
                labelText: 'Matricule (facultatif)',
                helperText: editing
                    ? 'Laissé vide : le matricule actuel est conservé.'
                    : 'Laissé vide : un matricule est attribué automatiquement.',
              ),
              validator: StudentValidator.matricule,
            ),
            const SizedBox(height: 4),
            InkWell(
              key: const Key('student-birth-date'),
              onTap: _pickBirthDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Date de naissance (facultative)',
                  suffixIcon: _birthDate == null
                      ? const Icon(Icons.calendar_month_outlined)
                      : IconButton(
                          tooltip: 'Effacer la date',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _birthDate = null),
                        ),
                  helperText: _birthDate == null
                      ? null
                      : '${ageOn(_birthDate!, today)} ans',
                ),
                child: Text(
                  _birthDate == null
                      ? 'Choisir une date'
                      : formatDate(_birthDate!),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('student-parent'),
              controller: _parent,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: StudentValidator.maxParentLength,
              decoration: const InputDecoration(
                labelText: 'Parent ou tuteur (facultatif)',
              ),
              validator: StudentValidator.parentName,
            ),
            TextFormField(
              key: const Key('student-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Téléphone du parent (facultatif)',
                hintText: '+224 620 00 00 00',
              ),
              validator: StudentValidator.phone,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('student-address'),
              controller: _address,
              minLines: 1,
              maxLines: 3,
              maxLength: StudentValidator.maxAddressLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Adresse (facultative)',
              ),
              validator: StudentValidator.address,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('student-save'),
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
