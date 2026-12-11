# Analyse des exigences

## Priorités retenues

Fiabilité, simplicité, conservation des données, qualité de l'interface.

## Décisions techniques

| Sujet | Choix | Raison |
|---|---|---|
| Version de Flutter | 3.44.9, figée | La 3.50 déprécie `material.dart` et change la configuration Android ; les bibliothèques sont en transition. Migration possible plus tard. |
| Base de données | `sqflite` avec SQL et migrations écrites à la main | Permis par le cahier des charges (« Drift ou une solution fiable ») ; pas de génération de code, le SQL se relit et se teste directement. |
| Dépendances | Ajoutées à l'étape qui les utilise | Moins de risques de conflit et APK plus léger. |
| Hors ligne | Aucune permission Internet dans l'APK release | Le workflow échoue si elle apparaît. |
| Données | `onDowngrade` refuse d'ouvrir une base plus récente | Ne jamais détruire des données. |

## Points d'attention pour les étapes suivantes

- **Signature** : la même clé doit servir à toutes les versions distribuées.
- **Sauvegarde (étape 9)** : avant elle, une désinstallation efface tout.
- **Sauvegarde automatique d’Android** : active par défaut, elle peut copier les
  données de l’application dans le compte Google du téléphone. Cela aide à les
  conserver, mais il s’agit de données d’élèves : à confirmer avant l’étape 3.
- **Photos et logo** : devront être inclus dans les sauvegardes.
- **Chiffrement des sauvegardes** et **empreinte du PIN** : une bibliothèque de
  cryptographie, absente de la liste initiale, sera nécessaire.
- **Notifications** : Android 13+ demande une autorisation à l'utilisateur.
- **Export Word** : à confirmer selon les bibliothèques disponibles ; PDF, Excel
  et CSV sont prioritaires.
- **Effectif** : à l'étape 2 c'est l'effectif *prévu*, saisi à la main. L'effectif
  réel sera compté à partir des élèves à l'étape 3.

## Questions à trancher pour les étapes 5 et 6

*Réponses par défaut appliquées en attendant votre avis : voir docs/CALCULS.md.*

1. Formule de la moyenne d'une matière (poids des interrogations, devoirs et
   compositions).
2. Découpage de l'année : trimestres ou semestres, et formule annuelle.
3. Ex æquo : classement « 1, 1, 3 » (proposé) ou « 1, 1, 2 ».
4. Arrondi : deux décimales (proposé).
