import 'package:flutter/material.dart';

import '../../../shared/widgets/upcoming_view.dart';

class StudentsScreen extends StatelessWidget {
  const StudentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Élèves')),
      body: const UpcomingView(
        icon: Icons.groups_outlined,
        title: 'Gestion des élèves',
        stage: 'étape 3',
        features: [
          'Ajouter, modifier et archiver les élèves',
          'Rechercher, filtrer et trier',
          'Matricule unique et fiche individuelle',
        ],
      ),
    );
  }
}
