import 'package:flutter/material.dart';

import 'empty_state.dart';

/// Erreur de lecture, avec possibilité de réessayer.
class ErrorView extends StatelessWidget {
  const ErrorView({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.error_outline,
        title: 'Lecture impossible',
        message:
            'Les données n’ont pas pu être lues. Elles n’ont pas été '
            'modifiées.',
        action: FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Réessayer'),
        ),
      ),
    );
  }
}
