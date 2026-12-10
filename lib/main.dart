import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'core/constants/app_info.dart';
import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/services/file_photo_store.dart';
import 'core/services/photo_cleanup.dart';
import 'core/services/photo_store.dart';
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
    final support = await getApplicationSupportDirectory();
    final photos = FilePhotoStore(Directory(p.join(support.path, 'photos')));
    try {
      await deleteUnusedPhotos(database, photos);
    } catch (error, stack) {
      // Un nettoyage raté ne doit jamais empêcher d'ouvrir l'application.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
    runApp(
      ProviderScope(
        // Pas de nouvelle tentative cachée : l'écran propose « Réessayer ».
        retry: (retryCount, error) => null,
        overrides: [
          databaseProvider.overrideWithValue(database),
          photoStoreProvider.overrideWithValue(photos),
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
