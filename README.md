# CHCU Score

Appli mobile de saisie de score de golf, pensée d'abord pour le **match play** sur les petits parcours (compacts, 9 trous, départs en shotgun).

- Joueurs désignés par un code court (CHCU, DANO…), parties de 1 à 4 joueurs.
- Match play (1 contre 1, 1 contre 2, 2 contre 2 ; camps de deux en scramble, meilleure balle ou foursome) ou stroke play brut.
- Parcours de 9, 9+9 ou 18 trous, départ sur n'importe quel trou.
- Carte de score, état du match en direct, envoi du résultat par mail ou message.

## État

- **iPhone** : première version en service.
- **Android** : à venir.

## Documentation

- [Cahier des charges V1](docs/cahier-des-charges-v1.md) : version de référence du détail fonctionnel.
- [Installation sur iPhone](docs/installation-iphone.md).

## Technique

Kotlin Multiplatform : logique partagée, écrans natifs.

- `shared/` : logique en Kotlin (codes joueurs, parcours et ordre des trous, match play, stroke play) et stockage SQLite (SQLDelight), avec ses tests. Le schéma est dans `shared/src/commonMain/sqldelight/`.
- `iosApp/` : écrans SwiftUI ; le projet Xcode est généré par XcodeGen à partir de `iosApp/project.yml`.
- `androidApp/` (à venir) : écrans Jetpack Compose.

Lancer les tests de la logique partagée :

```sh
./gradlew :shared:jvmTest
```

## Licence

Le code source est disponible, mais pas pour un usage commercial :

- **code** : [PolyForm Noncommercial 1.0.0](LICENSE.md) ;
- **documentation et icône** : [CC BY-NC 4.0](LICENSE-docs.md).

Usage personnel, modification et partage sont libres dans ce cadre. Ce n'est donc pas un logiciel « open source » au sens de l'OSI, qui exclut les restrictions d'usage.
