# Calculs des notes, moyennes et classements

Ces règles sont appliquées par `lib/features/grades/services/grade_calculator.dart`
et vérifiées par `test/features/grades/grade_calculator_test.dart` (tests
automatiques sur des cas calculés à la main).

> **Ce sont des choix par défaut.** Les questions de docs/ANALYSE.md (formule de
> la moyenne, trimestres ou semestres, ex æquo, arrondi) n'ont pas encore reçu de
> réponse. Si l'une de ces règles ne correspond pas à celle de votre école,
> dites-le : le changement ne touche que ce fichier de calcul.

## Notes

- Chaque évaluation a un **barème** (note maximale : 10, 20, 40…).
- Une note est un nombre **entre 0 et le barème**, avec au plus 2 décimales.
  Le négatif et le dépassement du barème sont refusés à la saisie **et** par
  l'enregistrement.
- **Une note absente n'est jamais un zéro.** Case vide = aucune ligne en base :
  l'élève n'est pas compté dans cette évaluation. Un vrai zéro est une note
  comme une autre.
- On ne peut pas baisser le barème d'une évaluation sous la plus haute note déjà
  saisie.

## Normalisation

Toutes les notes sont ramenées sur la **base des moyennes** (Paramètres, 20 par
défaut, entre 5 et 100) :

```
note normalisée = note ÷ barème × base
```

Exemple : 8 sur 10 donne 16 sur 20 ; 30 sur 40 donne 15 sur 20.

## Moyenne d'une matière (un trimestre)

Moyenne des notes normalisées, **pondérée par le coefficient de chaque
évaluation**, sur les évaluations du trimestre où l'élève a une note.

```
moyenne matière = Σ (note normalisée × coef. évaluation) ÷ Σ coef. évaluation
```

## Moyenne générale (un trimestre)

Moyenne des moyennes de matière, **pondérée par le coefficient de chaque
matière**, sur les matières où l'élève a au moins une note.

```
moyenne générale = Σ (moyenne matière × coef. matière) ÷ Σ coef. matière
```

Si l'élève n'a des notes que dans une partie des matières, la moyenne est
calculée sur ces matières et marquée **« Moyenne partielle : 1 matière sur 2 »**.
Elle n'est jamais présentée comme complète. Sans aucune note : pas de moyenne
(« — », rang « NC »), jamais 0.

## Année

- **Moyenne annuelle d'une matière** : moyenne simple de ses moyennes de
  trimestre disponibles.
- **Moyenne annuelle générale** : moyenne simple des moyennes générales de
  trimestre disponibles. Seuls les trimestres qui ont des notes comptent
  (affiché « Sur 2 trimestres »).

La moyenne annuelle générale n'est donc pas recalculée à partir des moyennes
annuelles par matière : si, au premier trimestre, une matière n'avait pas encore
de note, les deux résultats peuvent différer légèrement.

## Trimestre d'une évaluation

Chaque évaluation porte son trimestre (1, 2 ou 3). À la création il est proposé
d'après la date et les mois de début réglés dans Paramètres (septembre, janvier,
avril par défaut) ; l'enseignant peut le changer. Les moyennes utilisent ce
trimestre enregistré, pas la date.

## Classement

- Rang calculé sur les moyennes **arrondies à 2 décimales** (comme à l'écran) :
  deux élèves à 12,00 ont le même rang.
- **Ex æquo : 1, 1, 3** (le suivant saute les places occupées).
- Les élèves sans moyenne sont placés en dernier, par ordre alphabétique, avec
  le rang **NC**.
- Le rang d'une matière se calcule de la même façon, parmi les élèves qui ont
  une moyenne dans cette matière.
- La classe est celle où l'élève est inscrit **aujourd'hui** : un élève qui
  change de classe garde ses notes, mais elles figurent dans les résultats de
  son ancienne classe seulement tant qu'il y est inscrit. Un élève archivé
  n'apparaît dans les résultats que s'il a des notes.

## Statistiques de classe

- Moyenne de la classe : moyenne des moyennes générales des élèves classés.
- Plus forte et plus faible moyenne.
- **Taux de réussite** : part des élèves classés dont la moyenne arrondie est
  supérieure ou égale à la moitié de la base (10 sur 20).
- Par matière : moyenne, plus forte, plus faible, nombre d'élèves notés.

## Appréciations

Seuils proportionnels à la base (16 sur 20 = 8 sur 10) :

| Moyenne | Appréciation |
|---|---|
| ≥ 80 % de la base | Très bien |
| ≥ 70 % | Bien |
| ≥ 60 % | Assez bien |
| ≥ 50 % | Passable |
| ≥ 40 % | Insuffisant |
| moins | Faible |

## Arrondi

Deux décimales, la moitié arrondie vers le haut (12,345 → 12,35), sans erreur
de virgule flottante. Les calculs gardent la précision complète ; seul
l'affichage et la comparaison des rangs sont arrondis.

## Suppressions

Supprimer une matière supprime ses évaluations et leurs notes ; supprimer une
évaluation supprime ses notes ; supprimer un élève supprime ses notes. Chaque
confirmation annonce ce qui sera perdu.
