import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'core/constants/app_info.dart';
import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'features/settings/providers/settings_providers.dart';
import 'features/settings/services/settings_repository.dart';
import 'shared/widgets/startup_error_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final preferences = await SharedPreferences.getInstance();
    final database = await openAppDatabase(
      databaseFactory,
      p.join(await getDatabasesPath(), AppInfo.databaseFileName),
    );
    runApp(
      ProviderScope(
        // Pas de nouvelle tentative cachée : l'écran propose « Réessayer ».
        retry: (retryCount, error) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(preferences),
          ),
        ],
        child: const SmartProfApp(),
      ),
    );
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    runApp(StartupErrorApp(details: '$error'));
  }
}
