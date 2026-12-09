# SMART PROF

Application Android de gestion pédagogique pour les enseignants, écrite en
Flutter, entièrement hors ligne. Version **0.2.0** (étapes 1 et 2 sur 12).

## Ce que cette version fait

- Navigation à cinq sections : Accueil, Classes, Élèves, Suivi, Plus.
- Classes : créer, modifier, supprimer (avec confirmation), fiche détaillée,
  recherche, filtre par année scolaire, refus des doublons.
- Accueil : nombre de classes et effectif prévu de l'année, calculés depuis SQLite.
- Paramètres : enseignant, établissement, année scolaire, thème auto / clair / sombre.

Les élèves, présences, notes, bulletins, sauvegarde, PIN et statistiques **ne
sont pas encore développés** (voir [docs/ETAPES.md](docs/ETAPES.md)).

## État des vérifications

Dernière compilation GitHub Actions réussie : exécution du 8 décembre 2026
(Flutter 3.44.9, Java 17).

| Vérification | État |
|---|---|
| `flutter analyze` | réussi, aucun problème |
| `flutter test` : 30 tests (données SQLite, calculs, préférences, interface) | **30 réussis** |
| `flutter build apk --release` | réussi (APK de 53,3 Mo) |
| Absence de permission Internet dans l'APK | contrôlée par le workflow : aucune |
| Installation et essai sur un téléphone | **jamais fait** (voir docs/VERIFICATION.md) |

Les tests prouvent la logique, la base de données et les écrans dans un
environnement simulé. Ils ne remplacent pas un essai sur un vrai téléphone :
tant que la liste de docs/VERIFICATION.md n'est pas cochée, l'étape 2 n'est pas
considérée comme terminée.

L'APK de cette version est signé avec une clé **provisoire** (voir
docs/SIGNATURE.md).

## Obtenir l'APK avec GitHub Actions

1. Sur GitHub, créez un dépôt **vide** nommé par exemple `smart-prof`.
2. Sur un ordinateur, décompressez le projet, ouvrez un terminal dans le dossier :

   ```bash
   git init
   git add .
   git commit -m "SMART PROF 0.2.0 : étapes 1 et 2"
   git branch -M main
   git remote add origin https://github.com/VOTRE_COMPTE/smart-prof.git
   git push -u origin main
   ```

   Le dossier caché `.github` doit bien être envoyé : sans lui, rien ne se compile.
3. Onglet **Actions** → « Compilation SMART PROF ».
4. Quand la coche est verte, ouvrez l'exécution → **Artifacts** →
   `smart-prof-apk-essai` (ou `-signe`). Le ZIP contient l'APK universel.

**Avant de saisir de vraies données**, configurez la signature
([docs/SIGNATURE.md](docs/SIGNATURE.md)). Sans elle, installer une version
suivante oblige à désinstaller, ce qui efface les données.

5. Après la première réussite, téléchargez l'artefact `pubspec-lock` et ajoutez
   `pubspec.lock` à la racine du dépôt : les versions seront alors figées.

## Compiler sur un ordinateur

Flutter 3.44.9, Java 17 et le SDK Android sont nécessaires.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# résultat : build/app/outputs/flutter-apk/app-release.apk
```

## Documentation

- [Analyse des exigences](docs/ANALYSE.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Les 12 étapes](docs/ETAPES.md)
- [Signature de l'APK](docs/SIGNATURE.md)
- [Vérification sur téléphone](docs/VERIFICATION.md)
