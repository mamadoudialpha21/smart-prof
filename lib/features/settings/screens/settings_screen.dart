import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utilities/dates.dart';
import '../../../core/utilities/school_periods.dart';
import '../../../core/utilities/school_year.dart';
import '../../../shared/helpers/dialogs.dart';
import '../../../core/utilities/numbers.dart';
import '../../../shared/widgets/page_body.dart';
import '../../grades/services/grade_validator.dart';
import '../models/app_settings.dart';
import '../providers/settings_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Valeur de la liste pour « année automatique ».
  static const _automatic = '';

  late final TextEditingController _teacher;
  late final TextEditingController _school;
  late String _year;
  late List<int> _trimesters;
  late final TextEditingController _base;
  String? _baseError;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _teacher = TextEditingController(text: settings.teacherName);
    _school = TextEditingController(text: settings.schoolName);
    _year = settings.chosenSchoolYear ?? _automatic;
    _trimesters = [...settings.trimesterStartMonths];
    _base = TextEditingController(text: '${settings.averageBase}');
  }

  @override
  void dispose() {
    _teacher.dispose();
    _school.dispose();
    _base.dispose();
    super.dispose();
  }

  Future<void> _save(AppSettings settings, {String? confirmation}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(settingsProvider.notifier).save(settings);
      if (confirmation != null) showMessage(messenger, confirmation);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      showMessage(messenger, 'L’enregistrement a échoué. Réessayez.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final now = DateTime.now();
    final chosen = settings.chosenSchoolYear;
    final years = schoolYearChoices(now, extra: [?chosen]);
    final titles = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: PageBody(
        children: [
          Text('Mon établissement', style: titles),
          const SizedBox(height: 12),
          TextField(
            key: const Key('settings-teacher'),
            controller: _teacher,
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Nom de l’enseignant'),
          ),
          TextField(
            key: const Key('settings-school'),
            controller: _school,
            textCapitalization: TextCapitalization.words,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Nom de l’établissement',
            ),
          ),
          DropdownButtonFormField<String>(
            key: const Key('settings-year'),
            initialValue: _year,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Année scolaire'),
            items: [
              DropdownMenuItem(
                value: _automatic,
                child: Text('Automatique (${schoolYearFor(now)})'),
              ),
              for (final year in years)
                DropdownMenuItem(value: year, child: Text(year)),
            ],
            onChanged: (value) => setState(() => _year = value ?? _automatic),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('settings-save'),
            onPressed: () => _save(
              settings.withIdentity(
                teacherName: _teacher.text,
                schoolName: _school.text,
                chosenSchoolYear: _year == _automatic ? null : _year,
              ),
              confirmation: 'Paramètres enregistrés.',
            ),
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer'),
          ),
          const SizedBox(height: 28),
          Text('Trimestres', style: titles),
          const SizedBox(height: 4),
          const Text(
            'Mois où commence chaque trimestre. Ils servent aux rapports de '
            'présence et aux moyennes trimestrielles.',
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < 3; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<int>(
                key: Key('settings-trimester-${index + 1}'),
                initialValue: _trimesters[index],
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Début du trimestre ${index + 1}',
                ),
                items: [
                  for (var month = 1; month <= 12; month++)
                    DropdownMenuItem(
                      value: month,
                      child: Text(capitalizeFirst(monthNamesFr[month - 1])),
                    ),
                ],
                onChanged: (value) => setState(
                  () => _trimesters[index] = value ?? _trimesters[index],
                ),
              ),
            ),
          FilledButton.tonalIcon(
            key: const Key('settings-save-trimesters'),
            onPressed: () {
              final error = SchoolPeriods.validate(_trimesters);
              if (error != null) {
                showMessage(ScaffoldMessenger.of(context), error);
                return;
              }
              _save(
                settings.withTrimesterStartMonths(_trimesters),
                confirmation: 'Trimestres enregistrés.',
              );
            },
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer les trimestres'),
          ),
          const SizedBox(height: 28),
          Text('Notes et moyennes', style: titles),
          const SizedBox(height: 4),
          const Text(
            'Toutes les notes sont ramenées sur cette base pour calculer les '
            'moyennes, quel que soit le barème de chaque évaluation.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('settings-average-base'),
            controller: _base,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Moyennes sur',
              helperText: 'Par exemple 10 ou 20 (entre 5 et 100)',
              errorText: _baseError,
            ),
            onChanged: (_) {
              if (_baseError != null) setState(() => _baseError = null);
            },
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            key: const Key('settings-save-base'),
            onPressed: () {
              final base = parseDecimal(_base.text);
              final error = GradeValidator.averageBase(base);
              if (error != null) {
                setState(() => _baseError = error);
                return;
              }
              _save(
                settings.withAverageBase(base!.round()),
                confirmation: 'Base des moyennes enregistrée.',
              );
            },
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer la base'),
          ),
          const SizedBox(height: 28),
          Text('Apparence', style: titles),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
              ButtonSegment(value: ThemeMode.light, label: Text('Clair')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Sombre')),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (selection) =>
                _save(settings.withThemeMode(selection.first)),
          ),
        ],
      ),
    );
  }
}
