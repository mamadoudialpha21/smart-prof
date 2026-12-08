import 'package:flutter/material.dart';

import '../../../shared/widgets/upcoming_view.dart';

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Suivi')),
      body: const UpcomingView(
        icon: Icons.fact_check_outlined,
        title: 'Présences et notes',
        stage: 'étape 4',
        features: [
          'Faire l’appel par classe (étape 4)',
          'Matières, évaluations et saisie des notes (étape 5)',
          'Moyennes et classements (étape 6)',
        ],
      ),
    );
  }
}
