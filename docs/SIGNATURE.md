# Signer l'APK

Android n'accepte une mise à jour que si elle est signée avec la **même clé**
que la version installée. Sans clé à vous, GitHub utilise une clé provisoire qui
peut changer à chaque compilation.

## 1. Créer la clé (une seule fois)

Sur un ordinateur avec Java (ou Android Studio) :

```bash
keytool -genkeypair -v -keystore smart-prof.jks -storetype JKS \
  -keyalg RSA -keysize 2048 -validity 10000 -alias smartprof
```

Choisissez un mot de passe long, composé de lettres et de chiffres.

**Gardez `smart-prof.jks` et le mot de passe en lieu sûr, en deux endroits.**
S'ils sont perdus, plus aucune mise à jour ne sera possible. Ne les envoyez
jamais dans le dépôt et ne les partagez avec personne.

## 2. Convertir la clé en texte

- Linux / macOS : `base64 -w0 smart-prof.jks > cle.txt` (macOS : `base64 -i smart-prof.jks -o cle.txt`)
- Windows (PowerShell) : `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\smart-prof.jks")) | Set-Content -NoNewline cle.txt`

## 3. Ajouter les secrets GitHub

Dépôt → **Settings** → **Secrets and variables** → **Actions** → **New repository secret** :

| Nom | Valeur |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | contenu de `cle.txt` |
| `ANDROID_STORE_PASSWORD` | mot de passe de la clé |
| `ANDROID_KEY_ALIAS` | `smartprof` |
| `ANDROID_KEY_PASSWORD` | mot de passe de la clé |

Supprimez ensuite `cle.txt`. La compilation suivante publie `smart-prof-apk-signe`.

## Signer sur son ordinateur

Créez `android/key.properties` (ignoré par Git) :

```
storeFile=/chemin/complet/smart-prof.jks
storePassword=...
keyAlias=smartprof
keyPassword=...
```
