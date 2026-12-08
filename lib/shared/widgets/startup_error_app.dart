import 'package:flutter/material.dart';

/// Affiché si les données ne peuvent pas être ouvertes au démarrage.
/// Aucune donnée n'est effacée.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({required this.details, super.key});

  final String details;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'SMART PROF n’a pas pu ouvrir vos données. Rien n’a été '
                  'effacé. Ne désinstallez pas l’application : fermez-la, '
                  'puis ouvrez-la à nouveau.',
                ),
                const SizedBox(height: 16),
                SelectableText(details),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
