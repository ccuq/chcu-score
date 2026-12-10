# CHCU Score – cahier des charges V1

Appli mobile de saisie de score en match play, conçue pour un club compact 9 trous par 3, d'abord sur iPhone puis sur Android.

Choix technique : Kotlin Multiplatform, avec la logique partagée et des écrans natifs (SwiftUI sur iPhone et Apple Watch, Jetpack Compose sur Android). Code source disponible sur le dépôt GitHub public ccuq/chcu-score, pour un usage non commercial : licence PolyForm Noncommercial 1.0.0 pour le code, CC BY-NC 4.0 pour la documentation et l'icône. Installation sur iPhone via Xcode avec un compte développeur Apple payant (installation valable un an, sauvegarde automatique sur iCloud).

## Joueurs
- Fiche : prénom, nom, index, code de 2 à 4 lettres (modifiable), couleur, e-mail et téléphone facultatifs.
- L'index est enregistré mais pas utilisé en V1.
- Pas d'équipes enregistrées : un camp de deux est composé à la création du match.
- Partout dans l'appli, joueurs et camps sont désignés par leurs codes (« CHCU », « CHCU & DANO »).

Règle de proposition du code (en majuscules, sans accents) :
- prénom simple : ses 2 premières lettres (Christophe → CH) ;
- prénom composé : la première lettre de chaque prénom (Jean-Pierre → JP) ;
- puis les 2 premières lettres du nom (Cuq → CU).

Exemples : Christophe Cuq → CHCU, Jean-Pierre Martin → JPMA.

Sans nom : les 4 premières lettres du prénom (Christophe → CHRI, Jean-Pierre → JEAN). En cas de doublon, les 3 premières suivies de la 5e, puis de la 6e, etc. (CHRS).

Le code est unique. Si le code proposé est déjà pris, l'appli propose directement une variante libre :
1. la 1re lettre du nom suivie de sa 3e, puis de sa 4e, etc. (Cuq → CHCQ) ;
2. si le nom est épuisé, même principe sur le prénom simple : 1re lettre suivie de la 3e, puis de la 4e, etc. (Christophe → CRCU) ;
3. si aucune variante n'est libre, l'appli le signale et la fiche ne peut pas être enregistrée tant que le code n'est pas modifié à la main.

Un code saisi à la main et déjà pris est refusé de la même façon.

## Parcours
- Un seul club en V1, mais deux types de parcours prévus dès maintenant :
  - boucles de 9 trous : une ou plusieurs boucles nommées, combinables librement (club actuel : Rouge, Jaune, Blanc et Vert, ce dernier étant un mini-golf) ;
  - 18 trous : un parcours de 18 trous classique (aller et retour).
- Pour chaque trou : par (facultatif ; sans par, le match play fonctionne, seul l'écart au par n'est pas affiché) et classement HCP.
- Pour chaque boucle de 9 trous, et pour le 18 trous complet ainsi que l'aller et le retour : Slope et SSS, facultatifs et non utilisés en V1. Pour une partie de 18 trous sur deux boucles de 9, les valeurs se déduisent selon la règle WHS : SSS additionnés, Slope moyennés.
- Classement HCP : de 1 à 9 et unique dans chaque boucle de 9 trous ; de 1 à 18 et unique sur un parcours de 18 trous.
- Classement sur 18 d'une partie jouée sur deux boucles de 9 (deux boucles différentes ou deux fois la même) : un trou classé n dans sa boucle reçoit 2n − 1 au premier tour et 2n au second. Il n'est pas utilisé en V1 ; il servira aux coups rendus.

## Création d'un match
- Créé au moment de jouer. Date et heure proposées à l'instant présent, modifiables à la création et ensuite (menu de la partie), par exemple pour saisir une partie jouée sur une carte papier.
- De 1 à 4 joueurs, avec ou sans équipes : joueur seul (score en coups, sans match play), 1 contre 1, 1 contre 2, 2 contre 2. Match play quand les joueurs sont répartis en deux camps (1 contre 1, 1 contre 2, 2 contre 2). Sans camps, de 2 à 4 joueurs : stroke play brut, avec classement aux coups (le net viendra plus tard). À 2 joueurs, on choisit à la création entre 1 contre 1 en match play et chacun pour soi en stroke play.
- Départ en shotgun : on indique le trou de départ (ex. « départ du 3 rouge »). La saisie commence à ce trou et fait le tour de la boucle (3 à 9, puis 1 et 2). Sur un parcours en deux boucles de 9 trous, le second tour repart du même numéro de trou sur sa boucle (ex. 3 jaune). Sur un parcours de 18 trous, l'ordre est 3 à 18, puis 1 et 2, et la partie s'arrête là.
- Pour tout camp de deux joueurs, formule choisie au départ : scramble (un score d'équipe par trou), meilleure balle (score de chaque joueur, meilleur retenu) ou foursome (une balle jouée alternativement).
- Composition de la partie selon le type de parcours :
  - boucles de 9 trous : deux sélecteurs, premier tour (une des boucles) et second tour (Rien ou une des boucles, y compris la même) ;
  - 18 trous : 18 trous aller puis retour, 18 trous retour puis aller (départ par défaut du 10), 9 aller (1 à 9) ou 9 retour (10 à 18).

## Pendant la partie
- Saisie sur un seul téléphone, trou par trou. Mode de saisie choisi à la création de la partie : nombre de coups (totaux et carte de score), ou, en match play uniquement, résultat du trou seul (gagné, perdu, partagé) en un geste.
- Calculs en brut uniquement, en match play comme en stroke play.
- État du match affiché en permanence : égalité, x Up, match gagné x & y. Sur la page du trou, il figure à côté du nom du camp qui mène (« 2 Up », puis « 3 & 2 » une fois le match joué ; « = » à côté des deux camps en cas d'égalité), dont les cases de saisie sont mises en évidence en vert ; le nombre de trous à jouer s'affiche sous le numéro du trou. En stroke play, le classement reste affiché en haut de l'écran.
- Une fois le match joué, les trous restants peuvent être saisis pour le total de coups.
- La partie peut être terminée avant la fin, après confirmation : le résultat est figé aux trous joués (« Terminée · CHCU 1 Up après 7 trous ») et la saisie est bloquée. On peut la reprendre ensuite si besoin.

## Fin de partie
- Un bouton « Terminer la partie » termine la partie d'un appui et ramène à la liste des parties. Il apparaît sur le dernier trou et, en match play, dès que le match est joué avant la fin (ex. 3 & 2) : on peut alors terminer, ou continuer hors match pour noter les coups des trous restants.
- Résultat (match play, ou classement en stroke play) et carte de score : coups trou par trou, totaux par tour et total général, écart au par.
- En match play, la carte comporte à droite des scores de chaque camp une colonne d'avance : après chaque trou, « 1 Up », « 2 Up »… s'affiche à côté du camp en tête, « = » à côté des deux en cas d'égalité, et « 3 & 2 » sur le trou où le match se décide. Les trous joués ensuite (hors match) n'ont plus d'avance. L'envoi par mail ou message reprend l'état du match trou par trou.
- Envoi facultatif par mail ou par message aux joueurs dont les coordonnées sont renseignées : texte (résultat et scores trou par trou) accompagné d'une image de la carte.
- Historique de toutes les parties. Une partie supprimée est masquée, puis effacée définitivement deux mois après sa suppression ; d'ici là, on peut la rétablir depuis « Parties supprimées » dans les Réglages.

## Affichage
- Apparence au choix dans les Réglages : automatique (selon le réglage de l'iPhone), clair ou sombre. Le choix est conservé.

## Sauvegarde
- Données stockées sur le téléphone et incluses dans sa sauvegarde (iCloud sur iPhone).
- Sauvegarde automatique dans le dossier iCloud Drive de l'appli (« CHCU Score » dans Fichiers) : un seul fichier, remplacé à chaque sauvegarde, en quittant l'appli et à la fin de chaque partie. Il contient toutes les données (joueurs, parcours et parties, y compris les parties masquées) et reste disponible même si l'appli est supprimée. Rien n'est sauvegardé tant que l'appli est vide, pour ne pas écraser une sauvegarde existante.
- Les Réglages affichent la date de la dernière sauvegarde automatique, ou signalent qu'iCloud n'est pas disponible.
- Restauration, après confirmation, depuis la sauvegarde iCloud ou depuis un fichier choisi ailleurs (téléphone, iCloud Drive, Nextcloud…) : elle remplace toutes les données.
- Premier lancement sans données : l'appli propose de restaurer la sauvegarde iCloud si elle en trouve une, de choisir un fichier ailleurs, ou de commencer avec une appli vide.
- Envoi de la sauvegarde par le menu de partage (Mail, Nextcloud, AirDrop, Fichiers…).
- Sur Android : sauvegarde automatique standard du système (Google Drive), même format de fichier, mêmes fonctions de restauration et d'envoi.
- Synchronisation entre appareils et partage de parties (CloudKit) : plus tard, si le besoin se présente.

## Versions ultérieures
- Stableford et calculs en net.
- Coups rendus selon l'index et le classement HCP (WHS) : handicap de jeu = Index × Slope ÷ 113 + (SSS − Par), avec la moitié de l'index sur 9 trous ; coefficient selon la formule (simple 100 %, meilleure balle 90 %, foursome 50 % du total de l'équipe, scramble à 2 : 35 % du plus bas + 15 % du plus haut) ; le camp le plus bas joue à 0, l'autre reçoit la différence, répartie selon le classement HCP (un coup sur les trous classés 1 à n, un second au-delà de 18).
- Balle retenue à chaque coup en scramble.
- Plusieurs clubs.
- Statistiques.
- Apple Watch.
