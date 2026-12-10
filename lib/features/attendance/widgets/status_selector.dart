import 'package:flutter/material.dart';

import '../models/attendance.dart';
import 'status_style.dart';

/// Quatre boutons : présent, absent, retard, absence justifiée.
class StatusSelector extends StatelessWidget {
  const StatusSelector({
    required this.studentId,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int studentId;
  final AttendanceStatus value;
  final ValueChanged<AttendanceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final status in AttendanceStatus.values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _StatusButton(
                key: Key('status-$studentId-${status.code}'),
                status: status,
                selected: value == status,
                onTap: () => onChanged(status),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    required this.status,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AttendanceStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = status.color;
    return Semantics(
      button: true,
      selected: selected,
      label: status.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? color : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  status.icon,
                  size: 20,
                  color: selected ? Colors.white : color,
                ),
                const SizedBox(height: 2),
                Text(
                  status.letter,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
