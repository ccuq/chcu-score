# Installer CHCU Score sur son iPhone

## 1. Préparer le Mac (une seule fois)

1. Installer **Xcode** depuis l'App Store, l'ouvrir une première fois et laisser s'installer les composants iOS.
2. Xcode > Réglages > Comptes : ajouter son Apple ID. Il faut un compte développeur Apple payant : la sauvegarde automatique sur iCloud ne fonctionne pas avec un compte gratuit.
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

À refaire après chaque `git pull` qui ajoute ou retire des fichiers.

## 3. Lancer sur l'iPhone

1. Dans Xcode, cliquer sur le projet **ChcuScore** > cible **ChcuScore** > onglet **Signing & Capabilities** : choisir son équipe (celle du compte payant, pas la *Personal Team*).
   Pour ne pas avoir à la re-choisir après chaque `xcodegen`, relever son identifiant d'équipe (Build Settings > rechercher « Development Team », 10 caractères) et l'ajouter à son `~/.zshrc` :
   `export CHCUSCORE_TEAM=XXXXXXXXXX`
   Si Xcode refuse l'identifiant `fr.chcu.chcuscore`, le modifier dans `iosApp/project.yml` (par exemple en ajoutant ses initiales à la fin), ainsi que le conteneur `iCloud.fr.chcu.chcuscore` du même fichier, puis relancer `xcodegen`.
2. Brancher l'iPhone, le choisir en haut de la fenêtre comme destination, puis cliquer sur ▶ (⌘R).
3. Au premier lancement : sur l'iPhone, Réglages > Général > VPN et gestion de l'appareil > faire confiance au développeur.

La première compilation est longue (plusieurs minutes) : Gradle télécharge le compilateur Kotlin pour iOS. Les suivantes sont rapides.

L'installation est valable un an ; il suffit ensuite de relancer l'appli depuis Xcode. Les données sont conservées.

À la première compilation, Xcode déclare chez Apple le conteneur iCloud `iCloud.fr.chcu.chcuscore`. Si l'onglet **Signing & Capabilities** signale un problème dans la section iCloud, cocher ce conteneur (ou le créer avec **+**), puis relancer.

## En cas d'erreur

- *« Unable to locate a Java Runtime »* dans le journal de compilation : vérifier `brew install openjdk@21`.
- Erreur dans un fichier `.swift` ou `.kt` : copier le message complet (onglet des erreurs, icône ⚠︎ à gauche) pour le corriger.
