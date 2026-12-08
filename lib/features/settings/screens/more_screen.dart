import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../shared/widgets/page_body.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  static const _upcoming = <(IconData, String, int)>[
    (Icons.calendar_month_outlined, 'Calendrier et emploi du temps', 7),
    (Icons.picture_as_pdf_outlined, 'Bulletins et rapports', 8),
    (Icons.save_outlined, 'Sauvegarde et restauration', 9),
    (Icons.lock_outline, 'Code PIN et notifications', 10),
    (Icons.bar_chart, 'Statistiques et assistant', 11),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Plus')),
      body: PageBody(
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Paramètres'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.settings),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('À propos'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.about),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Modules à venir',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final (icon, title, stage) in _upcoming)
                  ListTile(
                    enabled: false,
                    leading: Icon(icon),
                    title: Text(title),
                    subtitle: Text('Prévu à l’étape $stage'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
