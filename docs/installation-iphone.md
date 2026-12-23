# Installer CHCU Score sur son iPhone

**À savoir avant de commencer**

- Il faut un compte développeur Apple payant : la sauvegarde automatique sur iCloud ne fonctionne pas avec un compte gratuit.
- L'installation est valable un an. Ensuite, il suffit de relancer l'appli depuis Xcode ; les données sont conservées.

## 1. Préparer le Mac et l'iPhone (une seule fois)

1. Installer **Xcode** depuis l'App Store, l'ouvrir une première fois et laisser s'installer les composants iOS.
2. Xcode > Réglages > Comptes : ajouter l'Apple ID du compte payant.
3. Dans le Terminal, avec [Homebrew](https://brew.sh) :

   ```sh
   brew install openjdk@21 xcodegen
   git clone https://github.com/ccuq/chcu-score.git ~/Developer/chcu-score
   ```

4. Sur l'iPhone : Réglages > Confidentialité et sécurité > **Mode développeur**, à activer (le téléphone redémarre).

## 2. Générer et ouvrir le projet

```sh
cd ~/Developer/chcu-score && git pull
cd iosApp && xcodegen
open ChcuScore.xcodeproj
```

À refaire après chaque `git pull` qui ajoute ou retire des fichiers, ou qui modifie `iosApp/project.yml`.

## 3. Choisir l'équipe de signature

Dans Xcode : projet **ChcuScore** > cible **ChcuScore** > onglet **Signing & Capabilities**, choisir l'équipe du compte payant (pas la *Personal Team*).

Pour ne pas avoir à la re-choisir après chaque `xcodegen`, relever son identifiant (Build Settings > rechercher « Development Team », 10 caractères) et l'ajouter à son `~/.zshrc` :

```sh
export CHCUSCORE_TEAM=XXXXXXXXXX
```

## 4. Lancer sur l'iPhone

1. Brancher l'iPhone, le choisir en haut de la fenêtre comme destination, puis cliquer sur ▶ (⌘R).
2. Au premier lancement : sur l'iPhone, Réglages > Général > VPN et gestion de l'appareil > faire confiance au développeur.

La première compilation est longue (plusieurs minutes) : Gradle télécharge le compilateur Kotlin pour iOS, et Xcode déclare chez Apple le conteneur iCloud `iCloud.fr.chcu.chcuscore`. Les suivantes sont rapides.

## En cas d'erreur

- **Identifiant `fr.chcu.chcuscore` refusé** : le modifier dans `iosApp/project.yml` (par exemple en ajoutant ses initiales à la fin), ainsi que le conteneur `iCloud.fr.chcu.chcuscore` du même fichier, puis relancer `xcodegen`.
- **Problème dans la section iCloud** de **Signing & Capabilities** : cocher le conteneur `iCloud.fr.chcu.chcuscore` (ou le créer avec **+**), puis relancer.
- **« Unable to locate a Java Runtime »** dans le journal de compilation : vérifier `brew install openjdk@21`.
- **Erreur dans un fichier `.swift` ou `.kt`** : copier le message complet (onglet des erreurs, icône ⚠︎ à gauche) pour le corriger.
