import 'package:flutter/material.dart';

import '../../../core/constants/app_info.dart';
import '../../../shared/widgets/page_body.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('À propos')),
      body: const PageBody(
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.school_outlined),
                  title: Text(AppInfo.name),
                  subtitle: Text('Version ${AppInfo.version}'),
                ),
                ListTile(
                  leading: Icon(Icons.wifi_off),
                  title: Text('Fonctionne sans Internet'),
                  subtitle: Text(
                    'Vos données sont enregistrées sur ce téléphone.',
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.warning_amber),
                  title: Text('Attention à la désinstallation'),
                  subtitle: Text(
                    'Désinstaller l’application ou effacer ses données '
                    'supprime vos classes. La sauvegarde en fichier arrivera '
                    'à l’étape 9.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
