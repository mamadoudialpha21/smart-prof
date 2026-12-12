import 'package:flutter/material.dart';

import '../../../core/utilities/clock_time.dart';

/// Champ « heure » : affiche HH:MM et ouvre le sélecteur d'heure (24 h).
class TimeField extends StatelessWidget {
  const TimeField({
    required this.fieldKey,
    required this.label,
    required this.minutes,
    required this.onChanged,
    super.key,
  });

  /// Clé du champ cliquable (utile aux tests).
  final Key fieldKey;
  final String label;
  final int minutes;
  final ValueChanged<int> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60),
      helpText: label,
      cancelText: 'Annuler',
      confirmText: 'Valider',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) onChanged(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: fieldKey,
      onTap: () => _pick(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.access_time),
        ),
        child: Text(formatMinutes(minutes)),
      ),
    );
  }
}
