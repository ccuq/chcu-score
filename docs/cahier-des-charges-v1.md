# CHCU Score – cahier des charges V1

Appli mobile de saisie de score de golf, en match play ou en stroke play, conçue pour un club compact 9 trous par 3. D'abord sur iPhone, puis sur Android.

## Règles clés
- Joueurs et camps sont désignés partout par leurs codes (« CHCU », « CHCU & DANO »).
- Tous les calculs sont en brut, en match play comme en stroke play.
- La saisie se fait sur un seul téléphone, trou par trou.
- Une partie peut commencer sur n'importe quel trou (départ en shotgun).
- Les données restent sur le téléphone et sont sauvegardées automatiquement.
- Index, Slope, SSS et classement HCP sont enregistrés mais n'entrent dans aucun calcul en V1.

## Choix techniques
- Kotlin Multiplatform : logique partagée, écrans natifs (SwiftUI sur iPhone, Jetpack Compose sur Android).
- Dépôt GitHub public ccuq/chcu-score, pour un usage non commercial : licence PolyForm Noncommercial 1.0.0 pour le code, CC BY-NC 4.0 pour la documentation et l'icône.
- Installation sur iPhone via Xcode avec un compte développeur Apple payant : valable un an, nécessaire à la sauvegarde automatique sur iCloud.

## Joueurs

### Fiche
- Prénom, nom, index, code de 2 à 4 lettres (modifiable), couleur ; e-mail et téléphone facultatifs.
- Pas d'équipes enregistrées : un camp de deux est composé à la création du match.

### Code proposé
Il est en majuscules, sans accents :
- prénom simple : ses 2 premières lettres (Christophe → CH) ;
- prénom composé : la première lettre de chaque prénom (Jean-Pierre → JP) ;
- puis les 2 premières lettres du nom (Cuq → CU).

Exemples : Christophe Cuq → CHCU, Jean-Pierre Martin → JPMA.

Sans nom : les 4 premières lettres du prénom (Christophe → CHRI, Jean-Pierre → JEAN). En cas de doublon, les 3 premières suivies de la 5e, puis de la 6e, etc. (CHRS).

### Code déjà pris
Le code est unique. Si le code proposé est déjà pris, l'appli propose directement une variante libre :
1. la 1re lettre du nom suivie de sa 3e, puis de sa 4e, etc. (Cuq → CHCQ) ;
2. si le nom est épuisé, même principe sur le prénom simple : 1re lettre suivie de la 3e, puis de la 4e, etc. (Christophe → CRCU) ;
3. si aucune variante n'est libre, l'appli le signale et la fiche ne peut pas être enregistrée tant que le code n'est pas modifié à la main.

Un code saisi à la main et déjà pris est refusé de la même façon.

## Parcours

### Types de parcours
Un seul club en V1, mais deux types de parcours :
- **boucles de 9 trous** : une ou plusieurs boucles nommées, combinables librement (club actuel : Rouge, Jaune, Blanc et Vert, ce dernier étant un mini-golf) ;
- **18 trous** : un parcours classique, aller et retour.

### Trous
- Par facultatif : sans lui, le match play fonctionne, seul l'écart au par n'est pas affiché.
- Classement HCP unique : de 1 à 9 dans chaque boucle de 9 trous, de 1 à 18 sur un parcours de 18 trous.

### Slope et SSS
- Facultatifs, pour chaque boucle de 9 trous, et pour le 18 trous complet ainsi que l'aller et le retour.
- Pour 18 trous joués sur deux boucles de 9, règle WHS : SSS additionnés, Slope moyennés.

### Classement HCP sur deux boucles de 9
Que les boucles soient différentes ou deux fois la même, un trou classé n dans sa boucle reçoit 2n − 1 au premier tour et 2n au second. Ce classement servira aux coups rendus.

## Création d'un match

### Date
Le match est créé au moment de jouer. Date et heure proposées à l'instant présent, modifiables à la création et ensuite (menu de la partie), par exemple pour saisir une partie jouée sur une carte papier.

### Joueurs et camps
De 1 à 4 joueurs :

| Joueurs | Sans camps | Deux camps (match play) |
|---|---|---|
| 1 | Score en coups | – |
| 2 | Stroke play | 1 contre 1 |
| 3 | Stroke play | 1 contre 2 |
| 4 | Stroke play | 2 contre 2 |

- À 2 joueurs, le choix entre match play et stroke play se fait à la création.
- Le stroke play donne un classement aux coups.

### Formule d'un camp de deux
Choisie au départ :
- **scramble** : un score d'équipe par trou ;
- **meilleure balle** : score de chaque joueur, le meilleur est retenu ;
- **foursome** : une balle jouée alternativement.

### Trous joués
- Boucles de 9 trous : deux sélecteurs, premier tour (une des boucles) et second tour (Rien ou une des boucles, y compris la même).
- 18 trous : 18 trous aller puis retour, 18 trous retour puis aller (départ par défaut du 10), 9 aller (1 à 9) ou 9 retour (10 à 18).

### Départ en shotgun
On indique le trou de départ (ex. « départ du 3 rouge »). La saisie commence à ce trou et fait le tour :
- boucle de 9 trous : 3 à 9, puis 1 et 2 ;
- deux boucles de 9 trous : le second tour repart du même numéro de trou sur sa boucle (ex. 3 jaune) ;
- parcours de 18 trous : 3 à 18, puis 1 et 2, et la partie s'arrête là.

### Mode de saisie
Choisi à la création :
- nombre de coups (totaux et carte de score) ;
- en match play uniquement, résultat du trou seul (gagné, perdu, partagé), en un geste.

## Pendant la partie

### État du match
Il est affiché en permanence, à côté du nom du camp qui mène :
- « 2 Up » pendant le match, « 3 & 2 » une fois le match joué ;
- « = » à côté des deux camps en cas d'égalité.

Sur la page du trou, les cases de saisie du camp qui mène sont mises en évidence en vert et le nombre de trous à jouer s'affiche sous le numéro du trou. En stroke play, le classement reste affiché en haut de l'écran.

### Terminer la partie
- **Fin normale** : le bouton « Terminer la partie » termine la partie d'un appui et ramène à la liste des parties. Il apparaît sur le dernier trou et, en match play, dès que le match est joué avant la fin (ex. 3 & 2).
- **Match joué avant la fin** : on peut terminer, ou continuer hors match pour noter les coups des trous restants.
- **Arrêt anticipé**, après confirmation : le résultat est figé aux trous joués (« Terminée · CHCU 1 Up après 7 trous ») et la saisie est bloquée. On peut reprendre la partie ensuite.

## Après la partie

### Résultat et carte de score
- Résultat du match play, ou classement en stroke play.
- Carte : coups trou par trou, totaux par tour et total général, écart au par.
- En match play, une colonne d'avance à droite des scores de chaque camp reprend après chaque trou l'affichage de l'état du match : « 1 Up », « = », puis « 3 & 2 » sur le trou où le match se décide. Les trous joués ensuite, hors match, n'ont pas d'avance.

### Envoi aux joueurs
Facultatif, par mail ou par message, aux joueurs dont les coordonnées sont renseignées : texte (résultat, scores et état du match trou par trou) accompagné d'une image de la carte.

### Historique
Toutes les parties sont conservées. Une partie supprimée est masquée, puis effacée définitivement après 60 jours ; d'ici là, on peut la rétablir depuis « Parties supprimées » dans les Réglages.

## Affichage
Apparence au choix dans les Réglages : automatique (selon le réglage de l'iPhone), clair ou sombre. Le choix est conservé.

## Sauvegarde

### Sauvegarde automatique
- Les données sont stockées sur le téléphone et incluses dans sa sauvegarde (iCloud sur iPhone).
- L'appli écrit aussi un fichier dans son dossier iCloud Drive (« CHCU Score » dans Fichiers), en quittant l'appli et à la fin de chaque partie. Ce fichier unique est remplacé à chaque sauvegarde.
- Il contient toutes les données (joueurs, parcours et parties, y compris les parties masquées) et reste disponible même si l'appli est supprimée.
- Rien n'est sauvegardé tant que l'appli est vide, pour ne pas écraser une sauvegarde existante.
- Les Réglages affichent la date de la dernière sauvegarde automatique, ou signalent qu'iCloud n'est pas disponible.

### Restauration et envoi
- Restauration, après confirmation, depuis la sauvegarde iCloud ou un fichier choisi ailleurs (téléphone, iCloud Drive, Nextcloud…) : elle remplace toutes les données.
- Premier lancement sans données : l'appli propose de restaurer la sauvegarde iCloud si elle en trouve une, de choisir un fichier ailleurs, ou de commencer avec une appli vide.
- Envoi de la sauvegarde par le menu de partage (Mail, Nextcloud, AirDrop, Fichiers…).

### Android
Sauvegarde automatique standard du système (Google Drive), même format de fichier, mêmes fonctions de restauration et d'envoi.

## Versions ultérieures
- Stableford et calculs en net.
- Coups rendus (voir ci-dessous).
- Balle retenue à chaque coup en scramble.
- Plusieurs clubs.
- Statistiques.
- Apple Watch (écrans SwiftUI).
- Synchronisation entre appareils et partage de parties (CloudKit), si le besoin se présente.

### Coups rendus (WHS)
- Handicap de jeu = Index × Slope ÷ 113 + (SSS − Par), avec la moitié de l'index sur 9 trous.
- Coefficient selon la formule : simple 100 %, meilleure balle 90 %, foursome 50 % du total de l'équipe, scramble à 2 : 35 % du plus bas + 15 % du plus haut.
- Le camp le plus bas joue à 0, l'autre reçoit la différence, répartie selon le classement HCP : un coup sur les trous classés 1 à n, un second au-delà de 18.
