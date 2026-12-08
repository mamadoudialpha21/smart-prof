# Architecture

```
lib/
  main.dart            ouverture des préférences et de la base, démarrage
  app.dart             MaterialApp : thème, langue, navigation
  core/
    constants/         informations de l'application, niveaux scolaires
    database/          ouverture SQLite, migrations, fournisseur Riverpod
    router/            GoRouter et barre de navigation
    theme/             couleurs et thèmes Material 3
    utilities/         texte, dates, année scolaire
    security/          (étape 10)
    services/          services communs (notifications, fichiers...)
  features/<module>/
    models/  services/  providers/  screens/  widgets/
  shared/
    widgets/  helpers/
```

## Circulation des données

Écran → fournisseur Riverpod → dépôt (interface) → SQLite.

- Les écrans ne contiennent pas de SQL.
- Les règles de saisie sont en Dart pur (`*_validator.dart`), testables seules,
  et doublées par des contraintes `CHECK` / `UNIQUE` dans la base.
- Les tests d'interface remplacent le dépôt par une version en mémoire ; le
  dépôt SQLite est testé à part sur une vraie base.

## Faire évoluer la base

Ajouter une entrée à la fin de `appMigrations`
(`lib/core/database/migrations.dart`). Ne jamais modifier une migration déjà
distribuée. Ajouter un test qui vérifie que les anciennes données sont conservées.
